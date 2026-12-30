#!/usr/bin/env python3
"""Native, read-only-by-default Ooonana Task Manager."""

from __future__ import annotations

import os
import pwd
import sys
import time
from collections import deque
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import Gdk, GLib, Gtk, Pango, apply_theme, button, chart_colors, header, label, message, run_async_task, window_is_visible  # noqa: E402
from gi.repository import GObject  # noqa: E402
from process_control import ProcessChanged, parse_process_stat, terminate_owned_process  # noqa: E402
from ui_preferences import transition_ms  # noqa: E402


def read_text(path: Path, limit: int = 65536) -> str:
    try:
        with path.open("r", encoding="utf-8", errors="replace") as stream:
            return stream.read(limit)
    except (OSError, ValueError):
        return ""


def read_number(path: Path) -> int | None:
    try:
        return int(read_text(path).strip())
    except ValueError:
        return None


def meminfo_values(text: str) -> dict[str, int]:
    values: dict[str, int] = {}
    for line in text.splitlines():
        key, _, raw = line.partition(":")
        if not raw:
            continue
        try:
            values[key] = int(raw.strip().split()[0])
        except (IndexError, ValueError):
            continue
    return values


def zram_consumption(base=Path("/sys/block")):
    original = compressed = physical = 0
    for device in base.glob("zram*"):
        try:
            data, packed, used = map(int, read_text(device / "mm_stat").split()[:3])
        except ValueError:
            continue
        if min(data, packed, used) >= 0:
            original += data
            compressed += packed
            physical += used
    return original, compressed, physical


def cpu_totals(text: str) -> tuple[int, int] | None:
    first = text.splitlines()[0] if text else ""
    fields = first.split()
    if not fields or fields[0] != "cpu" or len(fields) < 6:
        return None
    try:
        counters = [int(value) for value in fields[1:]]
    except ValueError:
        return None
    if any(counter < 0 for counter in counters):
        return None
    # Guest/guest-nice already contribute to user/nice; count them once.
    return sum(counters[:8]), counters[3] + counters[4]


def human_rate(value: float) -> str:
    if value >= 1024 * 1024:
        return f"{value / (1024 * 1024):.1f} MiB/s"
    if value >= 1024:
        return f"{value / 1024:.0f} KiB/s"
    return f"{value:.0f} B/s"


def disk_bytes(base=Path("/sys/block")) -> dict[tuple[str, int | None], tuple[int, int]]:
    counters = {}
    for device in base.glob("*"):
        if device.name.startswith(("loop", "ram", "zram", "dm-", "md", "sr")):
            continue
        fields = read_text(device / "stat").split()
        if len(fields) < 7:
            continue
        try:
            reads, writes = int(fields[2]), int(fields[6])
        except ValueError:
            continue
        if min(reads, writes) >= 0:
            # A reconnected USB disk can reuse the old device name.
            key = device.name, read_number(device / "diskseq")
            counters[key] = reads * 512, writes * 512
    return counters


def disk_delta(previous, current) -> tuple[int, int] | None:
    reads = writes = 0
    matched = False
    for key, (read, written) in current.items():
        prior = previous.get(key)
        if prior is None or read < prior[0] or written < prior[1]:
            continue
        reads += read - prior[0]
        writes += written - prior[1]
        matched = True
    return (reads, writes) if matched else None


def network_bytes(base: Path = Path("/sys/class/net")) -> tuple[str, int, int] | None:
    devices = []
    for device in base.glob("*"):
        if device.name == "lo":
            continue
        state = read_text(device / "operstate").strip()
        carrier = read_number(device / "carrier")
        if state in {"down", "lowerlayerdown", "notpresent", "dormant", "testing"} or carrier == 0:
            continue
        devices.append((state == "up" or carrier == 1, device))
    devices.sort(key=lambda item: (not item[0], not (item[1] / "wireless").exists(), item[1].name))
    for _active, device in devices:
        rx = read_number(device / "statistics/rx_bytes")
        tx = read_number(device / "statistics/tx_bytes")
        if rx is not None and tx is not None and rx >= 0 and tx >= 0:
            return device.name, rx, tx
    return None


def gpu_busy() -> tuple[str, float | None]:
    for card in sorted(Path("/sys/class/drm").glob("card[0-9]*")):
        vendor = read_text(card / "device/vendor").strip().lower()
        name = {"0x8086": "Intel GPU", "0x1002": "AMD GPU", "0x10de": "NVIDIA GPU"}.get(vendor, card.name)
        busy = read_number(card / "device/gpu_busy_percent")
        if busy is not None:
            return name, float(max(0, min(100, busy)))
        if vendor:
            return name, None
    return "GPU", None


def root_storage() -> tuple[int, int] | None:
    try:
        stat = os.statvfs("/")
    except OSError:
        return None
    total = stat.f_blocks * stat.f_frsize
    available = stat.f_bavail * stat.f_frsize
    return total, available


def thermal_fan_snapshot(
    hwmon_root: Path = Path("/sys/class/hwmon"),
    thermal_root: Path = Path("/sys/class/thermal"),
) -> tuple[str, str]:
    """Read exposed sensors only; never touch fan control or PWM nodes."""
    temperatures: list[tuple[int, str, float]] = []
    fans: list[tuple[str, int]] = []
    for chip in sorted(hwmon_root.glob("hwmon*")):
        chip_name = read_text(chip / "name").strip()
        for sensor in chip.glob("temp*_input"):
            raw = read_number(sensor)
            if raw is None or not -50000 <= raw <= 200000:
                continue
            label_text = read_text(sensor.with_name(sensor.name.replace("_input", "_label"))).strip()
            title = label_text or chip_name or sensor.stem
            priority = 0 if any(word in title.casefold() for word in ("package", "tctl", "cpu")) else 1
            temperatures.append((priority, title, raw / 1000))
        for sensor in chip.glob("fan*_input"):
            rpm = read_number(sensor)
            if rpm is None or rpm < 0:
                continue
            label_text = read_text(sensor.with_name(sensor.name.replace("_input", "_label"))).strip()
            fans.append((label_text or chip_name or sensor.stem, rpm))
    if not temperatures:
        for zone in sorted(thermal_root.glob("thermal_zone*")):
            title = read_text(zone / "type").strip()
            if "cpu" not in title.casefold() and "x86_pkg_temp" not in title.casefold():
                continue
            raw = read_number(zone / "temp")
            if raw is not None and -50000 <= raw <= 200000:
                temperatures.append((0, title, raw / 1000))
    temperatures.sort(key=lambda item: (item[0], item[1]))
    fans.sort(key=lambda item: item[0])
    temp_text = f"{temperatures[0][1]} {temperatures[0][2]:.0f}°C" if temperatures else "Temp unavailable"
    fan_text = f"{fans[0][0]} {fans[0][1]} RPM" if fans else "Fan unavailable"
    return temp_text, fan_text


class MetricCard(Gtk.Box):
    def __init__(self, title: str, percent_scale: bool = True):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.get_style_context().add_class("card")
        self.set_hexpand(True)
        self.percent_scale = percent_scale
        self.history: deque[float] = deque(maxlen=60)
        self.pack_start(label(title, "card-title"), False, False, 0)
        self.value = label("Checking...", "muted")
        self.value.set_max_width_chars(36)
        self.value.set_lines(3)
        self.value.set_ellipsize(Pango.EllipsizeMode.END)
        self.value.set_selectable(True)
        self.pack_start(self.value, False, False, 0)
        self.progress = Gtk.ProgressBar()
        self.progress.set_no_show_all(True)
        self.progress.get_accessible().set_name(title + " current sample")
        self.pack_start(self.progress, False, False, 0)
        self.chart = Gtk.DrawingArea()
        self.chart.set_no_show_all(True)
        self.chart.get_accessible().set_name(title + " recent samples")
        display = Gdk.Display.get_default()
        monitor = (display.get_primary_monitor() or display.get_monitor(0)) if display else None
        self.chart.set_size_request(-1, 40 if monitor and monitor.get_geometry().height <= 800 else 54)
        self.chart.connect("draw", self.draw_chart)
        self.pack_start(self.chart, True, True, 0)

    def update(self, text: str, sample: float | None) -> None:
        if self.value.get_text() != text:
            self.value.set_text(text)
            self.value.set_tooltip_text(text)
            self.value.get_accessible().set_description(text)
        # Constant history still needs to advance until old peaks scroll out.
        changed = sample is not None and (len(self.history) < self.history.maxlen
                  or any(value != max(0.0, sample) for value in self.history))
        if sample is not None:
            self.history.append(max(0.0, sample))
        else:
            self.history.clear()
        self.progress.set_visible(sample is not None)
        self.chart.set_visible(sample is not None)
        peak = 100.0 if self.percent_scale else max(1.0, max(self.history, default=0.0))
        fraction = min(1.0, max(0.0, (sample or 0.0) / peak))
        if self.progress.get_fraction() != fraction:
            self.progress.set_fraction(fraction)
        if changed:
            self.chart.queue_draw()

    def draw_chart(self, area: Gtk.DrawingArea, cr) -> bool:
        width = area.get_allocated_width()
        height = area.get_allocated_height()
        colors = chart_colors()
        cr.set_source_rgb(*colors["background"])
        cr.rectangle(0, 0, width, height)
        cr.fill()
        cr.set_source_rgb(*colors["grid"])
        for fraction in (0.25, 0.5, 0.75):
            y = height * fraction
            cr.move_to(0, y)
            cr.line_to(width, y)
        cr.set_line_width(1)
        cr.stroke()
        if len(self.history) < 2:
            return False
        peak = 100.0 if self.percent_scale else max(1.0, max(self.history))
        cr.set_source_rgb(*colors["accent"])
        cr.set_line_width(2)
        values = list(self.history)
        for index, value in enumerate(values):
            x = index * max(1, width - 2) / max(1, len(values) - 1) + 1
            y = height - 2 - min(1.0, value / peak) * max(1, height - 4)
            if index == 0:
                cr.move_to(x, y)
            else:
                cr.line_to(x, y)
        cr.stroke()
        return False


class TaskManagerWindow(Gtk.Window):
    COLUMNS = (("Name", 0), ("PID", 1), ("CPU %", 2), ("RAM MiB", 3), ("User", 4), ("State", 5), ("Command", 6))

    def __init__(self):
        super().__init__(title="Ooonana Task Manager")
        self.set_default_size(1000, 620)
        self.set_size_request(460, 280)
        self.bar = header(self, "Task Manager", "Processes and performance", "utilities-system-monitor-symbolic")
        self.previous_cpu: tuple[int, int] | None = None
        self.previous_process_cpu: tuple[int, int] | None = None
        self.previous_process_ticks: dict[tuple[int, int], int] = {}
        self.previous_disk = None
        self.previous_network: tuple[str, int, int, float] | None = None
        self.users: dict[int, str] = {}
        self.closed = False
        self.confirming = False
        self.refresh_timer = 0
        self.sampling = False
        self.waiting_for_view = True
        self.layout_key = None

        root = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        self.add(root)
        self.stack = Gtk.Stack()
        self.stack.set_transition_type(Gtk.StackTransitionType.SLIDE_LEFT_RIGHT)
        self.stack.set_transition_duration(transition_ms())
        sidebar = self.sidebar = Gtk.StackSidebar()
        sidebar.set_stack(self.stack)
        sidebar.set_size_request(175, -1)
        sidebar.set_no_show_all(True)
        sidebar.get_style_context().add_class("sidebar")
        root.pack_start(sidebar, False, False, 0)
        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.page_picker = Gtk.ComboBoxText()
        self.page_picker.set_margin_start(12)
        self.page_picker.set_margin_end(12)
        self.page_picker.set_margin_top(8)
        self.page_picker.set_no_show_all(True)
        self.page_picker.get_accessible().set_name("Task Manager page")
        for key, title in (("processes", "Processes"), ("performance", "Performance")):
            self.page_picker.append(key, title)
        self.page_picker.set_active_id("processes")
        self.page_picker.connect("changed", lambda widget: self.stack.set_visible_child_name(widget.get_active_id()))
        content.pack_start(self.page_picker, False, False, 0)
        content.pack_start(self.stack, True, True, 0)
        root.pack_start(content, True, True, 0)
        self.stack.add_titled(self.build_processes(), "processes", "Processes")
        self.stack.add_titled(self.build_performance(), "performance", "Performance")
        self.stack.set_visible_child_name("processes")
        self.stack.connect("notify::visible-child-name", self.page_changed)
        self.connect("size-allocate", self.resized)
        self.resized(self, self.get_default_size())
        self.connect("destroy", self.on_destroy)
        self.connect("map-event", self.resume_if_visible)
        self.connect("focus-in-event", self.resume_if_visible)
        self.refresh_timer = GLib.timeout_add_seconds(2, self.refresh)

    def resume_if_visible(self, *_args):
        if self.waiting_for_view:
            self.refresh()
        return False

    def page_changed(self, *_args) -> None:
        self.page_picker.set_active_id(self.stack.get_visible_child_name())
        self.refresh()

    def build_processes(self) -> Gtk.Widget:
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        page.set_border_width(18)
        self.process_title = label("Running tasks", "page-title")
        self.process_title.set_no_show_all(True)
        page.pack_start(self.process_title, False, False, 0)
        toolbar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.search = Gtk.SearchEntry()
        self.search.set_placeholder_text("Search name, PID, user, command")
        self.search.set_width_chars(12)
        self.search.get_accessible().set_name("Search tasks by name, PID, user or command")
        self.search.set_tooltip_text("Search name, PID, user or command")
        self.search.connect("search-changed", self.search_changed)
        self.toolbar = toolbar
        toolbar.pack_start(self.search, True, True, 0)
        actions = self.actions = Gtk.Box(spacing=8)
        actions.pack_start(button("Refresh", "view-refresh-symbolic", lambda *_: self.refresh()), False, False, 0)
        self.end_button = button("End task", "window-close-symbolic", self.end_selected, "destructive-action")
        self.end_button.set_sensitive(False)
        actions.pack_start(self.end_button, False, False, 0)
        toolbar.pack_start(actions, False, False, 0)
        page.pack_start(toolbar, False, False, 0)

        self.store = Gtk.ListStore(str, int, float, float, str, str, str, GObject.TYPE_UINT64, GObject.TYPE_UINT)
        # ListStore iterators survive sorting and insertion until their row is removed.
        self.process_cache: dict[tuple[int, int], tuple[Gtk.TreeIter, tuple]] = {}
        self.filtered = self.store.filter_new()
        self.filtered.set_visible_func(self.visible_process)
        self.sorted = Gtk.TreeModelSort(model=self.filtered)
        self.sorted.set_sort_column_id(2, Gtk.SortType.DESCENDING)
        self.tree = Gtk.TreeView(model=self.sorted)
        self.tree.set_headers_clickable(True)
        self.tree.set_enable_search(False)
        self.tree.get_accessible().set_name("Running tasks; Ctrl+C copies selected task details")
        self.tree.set_has_tooltip(True)
        self.tree.connect("query-tooltip", self.query_tooltip)
        self.tree.connect("key-press-event", self.tree_key)
        self.tree.get_selection().connect("changed", self.selection_changed)
        for title, column_id in self.COLUMNS:
            renderer = Gtk.CellRendererText()
            if column_id in (0, 4, 6):
                renderer.set_property("ellipsize", Pango.EllipsizeMode.END)
            if column_id in (2, 3):
                renderer.set_property("xalign", 1.0)
                column = Gtk.TreeViewColumn(title, renderer)
                column.set_cell_data_func(renderer, self.render_numeric, column_id)
            else:
                column = Gtk.TreeViewColumn(title, renderer, text=column_id)
            column.set_sort_column_id(column_id)
            column.set_resizable(True)
            column.set_sizing(Gtk.TreeViewColumnSizing.FIXED)
            base_width = (160, 72, 72, 90, 96, 56, 240)[column_id]
            header_width = self.tree.create_pango_layout(title).get_pixel_size()[0] + 36
            sample = {1: "2147483647", 2: "100.0", 3: "99999999.9"}.get(column_id, "")
            value_width = self.tree.create_pango_layout(sample).get_pixel_size()[0] + 20
            column.set_fixed_width(max(base_width, header_width, value_width))
            column.set_min_width(56 if column_id != 6 else 180)
            if column_id == 6:
                column.set_expand(True)
            self.tree.append_column(column)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        scroll.add(self.tree)
        page.pack_start(scroll, True, True, 0)
        self.process_empty = label("No matching tasks. Clear search to show all.", "muted")
        self.process_empty.set_no_show_all(True)
        page.pack_start(self.process_empty, False, False, 0)
        self.process_summary = label("Reading processes...", "muted")
        page.pack_start(self.process_summary, False, False, 0)
        return page

    def render_numeric(self, _column, renderer, model, row_iter, column_id) -> None:
        renderer.set_property("text", f"{model[row_iter][column_id]:.1f}")

    def build_performance(self) -> Gtk.Widget:
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        page.set_border_width(18)
        self.performance_title = label("Performance", "page-title")
        self.performance_title.set_no_show_all(True)
        page.pack_start(self.performance_title, False, False, 0)
        page.pack_start(label("Updates every 2 seconds. Rates show actual traffic.", "muted"), False, False, 0)
        grid = Gtk.Grid(column_spacing=12, row_spacing=12)
        self.metric_grid = grid
        grid.set_column_homogeneous(True)
        self.metrics = {
            "cpu": MetricCard("CPU"),
            "ram": MetricCard("RAM"),
            "gpu": MetricCard("GPU"),
            "disk": MetricCard("Disk read / write", False),
            "network": MetricCard("Wi-Fi / network", False),
            "storage": MetricCard("Root storage"),
        }
        for index, widget in enumerate(self.metrics.values()):
            grid.attach(widget, index % 2, index // 2, 1, 1)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroll.add(grid)
        page.pack_start(scroll, True, True, 0)
        return page

    def resized(self, _widget, allocation):
        compact = allocation.width < 760
        short = allocation.height < 555
        padding = 12 if short else 18
        content = allocation.width - (0 if compact else 175) - 2 * padding
        columns = 2 if content >= 640 else 1
        # Keep search and actions together whenever the current font allows.
        required = self.search.get_preferred_width()[0] + self.actions.get_preferred_width()[0] + self.toolbar.get_spacing()
        stacked = content < max(420, required)
        key = compact, short, columns, stacked
        if key == self.layout_key:
            return
        self.layout_key = key
        self.sidebar.set_visible(not compact)
        self.page_picker.set_visible(compact)
        self.bar.set_subtitle(None if short else "Processes and performance")
        self.bar.set_has_subtitle(not short)
        for title in (self.process_title, self.performance_title):
            title.set_visible(not compact and not short)
            title.get_parent().set_border_width(padding)
            title.get_parent().set_spacing(8 if short else 12)
        self.toolbar.set_orientation(Gtk.Orientation.VERTICAL if stacked else Gtk.Orientation.HORIZONTAL)
        for widget in self.metrics.values():
            self.metric_grid.remove(widget)
        for index, widget in enumerate(self.metrics.values()):
            self.metric_grid.attach(widget, index % columns, index // columns, 1, 1)
        self.metric_grid.show_all()

    def search_changed(self, *_args):
        self.filtered.refilter()
        self.update_summary()

    def update_summary(self):
        visible, total = len(self.filtered), len(self.store)
        query = bool(self.search.get_text().strip())
        count = f"{visible} of {total} tasks" if query else f"{total} task" + ("" if total == 1 else "s")
        summary = count + "  •  Click headers to sort  •  Ctrl+C copies details"
        if self.process_summary.get_text() != summary:
            self.process_summary.set_text(summary)
        empty = "No matching tasks. Clear search to show all." if query else "No tasks available. Refresh to retry."
        if not visible and self.process_empty.get_text() != empty:
            self.process_empty.set_text(empty)
        self.process_empty.set_visible(visible == 0)

    @staticmethod
    def row_details(row):
        return f"{row[0]}\nPID {row[1]} • User {row[4]} • State {row[5]}\nCPU {row[2]:.1f}% • RAM {row[3]:.1f} MiB\n{row[6]}"

    def query_tooltip(self, _tree, x, y, keyboard, tooltip):
        if keyboard:
            model, row_iter = self.tree.get_selection().get_selected()
            if row_iter is None:
                return False
            path = model.get_path(row_iter)
        else:
            x, y = self.tree.convert_widget_to_bin_window_coords(x, y)
            found = self.tree.get_path_at_pos(x, y)
            if found is None:
                return False
            path = found[0]
            model = self.sorted
            row_iter = model.get_iter(path)
        row = model[row_iter]
        text = self.row_details(row)
        detail = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        monitor = self.get_display().get_monitor_at_window(self.get_window())
        width = monitor.get_workarea().width if monitor else 640
        char_width = max(1, self.tree.create_pango_layout("0").get_pixel_size()[0])
        chars = max(12, min(48, (width - 64) // char_width))
        for caption in (f"PID {row[1]} · {row[0]}",
                        f"CPU {row[2]:.1f}% · RAM {row[3]:.1f} MiB · User {row[4]}",
                        row[6], "Ctrl+C copies full details."):
            line = label(caption, wrap=False)
            line.set_max_width_chars(chars)
            line.set_ellipsize(Pango.EllipsizeMode.END)
            detail.pack_start(line, False, False, 0)
        detail.get_accessible().set_description(text)
        detail.show_all()
        tooltip.set_custom(detail)
        self.tree.set_tooltip_row(tooltip, path)
        return True

    def tree_key(self, _widget, event):
        if event.state & Gdk.ModifierType.CONTROL_MASK and event.keyval in (Gdk.KEY_c, Gdk.KEY_C):
            model, row_iter = self.tree.get_selection().get_selected()
            if row_iter is not None:
                Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(self.row_details(model[row_iter]), -1)
            return True
        return False

    def visible_process(self, model, row_iter, _data=None) -> bool:
        query = self.search.get_text().strip().casefold()
        if not query:
            return True
        row = model[row_iter]
        return query in " ".join((row[0], str(row[1]), row[4], row[6])).casefold()

    def selection_changed(self, selection) -> None:
        model, row_iter = selection.get_selected()
        allowed = bool(not self.confirming and row_iter is not None and os.getuid() != 0 and model[row_iter][8] == os.getuid() and model[row_iter][1] not in (1, os.getpid()))
        self.end_button.set_sensitive(allowed)

    def selected_identity(self) -> tuple[int, int, str, int] | None:
        model, row_iter = self.tree.get_selection().get_selected()
        if row_iter is None:
            return None
        row = model[row_iter]
        return int(row[1]), int(row[7]), str(row[0]), int(row[8])

    def end_selected(self, *_args) -> None:
        if self.closed or self.confirming:
            return
        selected = self.selected_identity()
        if selected is None:
            return
        pid, starttime, name, owner = selected
        if os.getuid() == 0 or owner != os.getuid() or pid in (1, os.getpid()):
            message(self, "End task refused", "Only your own tasks can be stopped.", Gtk.MessageType.WARNING)
            return
        self.confirming = True
        self.selection_changed(self.tree.get_selection())
        display_name = name if len(name) <= 48 else name[:45] + "…"
        dialog = Gtk.MessageDialog(
            transient_for=self, modal=True, message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE, text=f"End {display_name} (PID {pid})?",
        )
        dialog.set_destroy_with_parent(True)
        for child in dialog.get_message_area().get_children():
            if isinstance(child, Gtk.Label):
                child.set_line_wrap_mode(Pango.WrapMode.WORD_CHAR)
                child.set_max_width_chars(40)
                child.set_tooltip_text(name)
        dialog.format_secondary_text("Unsaved work in this task may be lost.")
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        dialog.add_button("End task", Gtk.ResponseType.OK)
        dialog.get_widget_for_response(Gtk.ResponseType.OK).get_style_context().add_class("destructive-action")
        dialog.set_default_response(Gtk.ResponseType.CANCEL)
        try:
            accepted = dialog.run() == Gtk.ResponseType.OK
        finally:
            dialog.destroy()
            self.confirming = False
            if not self.closed:
                self.selection_changed(self.tree.get_selection())
        if not accepted or self.closed:
            return
        try:
            terminate_owned_process(pid, starttime, owner)
        except ProcessChanged as error:
            message(self, "Task changed", str(error), Gtk.MessageType.WARNING)
        except (OSError, RuntimeError) as error:
            message(self, "End task failed", str(error), Gtk.MessageType.ERROR)
        self.refresh()

    def process_rows(self, total_delta: int) -> list[tuple]:
        rows = []
        next_ticks: dict[tuple[int, int], int] = {}
        for entry in Path("/proc").iterdir():
            if not entry.name.isdigit():
                continue
            pid = int(entry.name)
            parsed = parse_process_stat(read_text(entry / "stat"))
            if parsed is None:
                continue
            state, ticks, starttime = parsed
            info = {}
            for line in read_text(entry / "status").splitlines():
                if line.startswith(("Name:", "Uid:", "VmRSS:")):
                    field, _, value = line.partition(":")
                    info[field] = value.strip()
                    if len(info) == 3:
                        break
            name = info.get("Name") or entry.name
            try:
                uid = int(info["Uid"].split()[0])
                rss_mib = int(info.get("VmRSS", "0").split()[0]) / 1024
            except (KeyError, IndexError, ValueError):
                continue
            if uid < 0 or uid > 0xffffffff or rss_mib < 0:
                continue
            if uid not in self.users:
                try:
                    self.users[uid] = pwd.getpwuid(uid).pw_name
                except KeyError:
                    self.users[uid] = str(uid)
            try:
                with (entry / "cmdline").open("rb") as stream:
                    command = " ".join(stream.read(512).replace(b"\0", b" ").decode("utf-8", "replace").split())
            except OSError:
                command = ""
            key = pid, starttime
            prior = self.previous_process_ticks.get(key, ticks)
            cpu = 100.0 * max(0, ticks - prior) / total_delta if total_delta > 0 else 0.0
            next_ticks[key] = ticks
            rows.append((name, pid, round(cpu, 1), round(rss_mib, 1), self.users[uid], state, command or name, starttime, uid))
        self.previous_process_ticks = next_ticks
        return rows

    def collect_sample(self, page):
        cpu = cpu_totals(read_text(Path("/proc/stat")))
        if page == "processes":
            previous = self.previous_process_cpu
            self.previous_process_cpu = cpu
            delta = max(0, cpu[0] - previous[0]) if cpu and previous else 0
            return 0, self.process_rows(delta)
        return 0, {
            "time": time.monotonic(), "cpu": cpu, "thermal": thermal_fan_snapshot(),
            "memory": meminfo_values(read_text(Path("/proc/meminfo"))),
            "zram": zram_consumption(), "gpu": gpu_busy(), "disk": disk_bytes(),
            "network": network_bytes(), "storage": root_storage(),
        }

    def visible_page(self):
        if self.closed or not window_is_visible(self):
            return None
        return self.stack.get_visible_child_name()

    def refresh(self) -> bool:
        page = self.visible_page()
        self.waiting_for_view = page is None
        if page is None or self.sampling:
            return not self.closed
        self.sampling = True

        def finish(status, sample):
            self.sampling = False
            visible = self.visible_page()
            if visible is None:
                return False
            if visible != page:
                self.refresh()
            elif status:
                print(f"Task Manager sampling failed: {sample}", file=sys.stderr)
            elif page == "processes":
                self.update_processes(sample)
            else:
                self.update_performance(sample)
            return False

        run_async_task(lambda: self.collect_sample(page), finish)
        return True

    def update_processes(self, rows) -> None:
        selected = self.selected_identity()
        current = {}
        for row in rows:
            key = row[1], row[7]
            cached = self.process_cache.get(key)
            if cached is None:
                current[key] = self.store.append(row), row
            elif cached[1] != row:
                # Send one model change for the changed columns, even while sorted.
                changes = {i: value for i, value in enumerate(row) if cached[1][i] != value}
                self.store.set(cached[0], changes)
                current[key] = cached[0], row
            else:
                current[key] = cached
        for key in self.process_cache.keys() - current.keys():
            self.store.remove(self.process_cache[key][0])
        self.process_cache = current
        if selected and (selected[0], selected[1]) not in current:
            self.tree.get_selection().unselect_all()
        self.selection_changed(self.tree.get_selection())
        self.update_summary()

    def update_performance(self, sample) -> None:
        now = sample["time"]
        cpu = sample["cpu"]
        temperature, fan = sample["thermal"]
        total_delta = cpu[0] - self.previous_cpu[0] if cpu and self.previous_cpu else 0
        idle_delta = cpu[1] - self.previous_cpu[1] if cpu and self.previous_cpu else 0
        if total_delta > 0 and 0 <= idle_delta <= total_delta:
            cpu_percent = 100.0 * (total_delta - idle_delta) / total_delta
            self.metrics["cpu"].update(f"{cpu_percent:.0f}% total • {temperature} • {fan}", cpu_percent)
        else:
            self.metrics["cpu"].update("Sampling CPU..." if cpu else "CPU counter unavailable", None)
        self.previous_cpu = cpu

        memory = sample["memory"]
        total = memory.get("MemTotal", 0)
        available = memory.get("MemAvailable", memory.get("MemFree"))
        if total > 0 and available is not None and 0 <= available <= total:
            percent = 100.0 * (total - available) / total
            swap_total = memory.get("SwapTotal", 0)
            swap_used = max(0, swap_total - memory.get("SwapFree", 0))
            original, _compressed, physical = sample["zram"]
            zram = f" • zram physical {physical / 1048576:.0f} MiB ({original / physical:.1f}x effective)" if physical else ""
            self.metrics["ram"].update(f"{percent:.0f}% used • {available / 1048576:.1f} GiB available • swap {swap_used / 1048576:.1f}/{swap_total / 1048576:.1f} GiB" + zram, percent)
        else:
            self.metrics["ram"].update("RAM counter unavailable", None)
        gpu_name, busy = sample["gpu"]
        self.metrics["gpu"].update(f"{gpu_name}: {busy:.0f}%" if busy is not None else f"{gpu_name}: counter unavailable", busy)

        disk = sample["disk"]
        delta = disk_delta(self.previous_disk[0], disk) if disk and self.previous_disk else None
        if delta is not None:
            elapsed = max(0.1, now - self.previous_disk[1])
            read_rate, write_rate = delta[0] / elapsed, delta[1] / elapsed
            self.metrics["disk"].update(f"Read {human_rate(read_rate)}  •  Write {human_rate(write_rate)}", read_rate + write_rate)
        else:
            self.metrics["disk"].update("Sampling disk..." if disk else "Disk counters unavailable", None)
        self.previous_disk = (disk, now) if disk else None

        network = sample["network"]
        if network:
            interface, rx, tx = network
            if self.previous_network and self.previous_network[0] == interface:
                _, prior_rx, prior_tx, prior_time = self.previous_network
                elapsed = max(0.1, now - prior_time)
                down = max(0, rx - prior_rx) / elapsed
                up = max(0, tx - prior_tx) / elapsed
                self.metrics["network"].update(f"{interface}: ↓ {human_rate(down)}  ↑ {human_rate(up)}", down + up)
            else:
                self.metrics["network"].update(f"{interface}: sampling...", 0.0)
            self.previous_network = interface, rx, tx, now
        else:
            self.metrics["network"].update("No active interface counter", None)
            self.previous_network = None

        storage = sample["storage"]
        if storage and storage[0] > 0:
            capacity, free = storage
            percent = 100.0 * max(0, capacity - free) / capacity
            self.metrics["storage"].update(f"{percent:.0f}% used • {free / (1024 ** 3):.1f} GiB available", percent)
        else:
            self.metrics["storage"].update("Storage counter unavailable", None)

    def on_destroy(self, *_args) -> None:
        self.closed = True
        if self.refresh_timer:
            GLib.source_remove(self.refresh_timer)
            self.refresh_timer = 0
        if Gtk.main_level():
            Gtk.main_quit()


def main() -> None:
    if "--dry-run" in sys.argv:
        print("Ooonana Task Manager: processes search sort end-task CPU GPU RAM disk Wi-Fi")
        print("OOONANA_TASK_MANAGER_OK")
        return
    apply_theme()
    window = TaskManagerWindow()
    window.show_all()
    if "--performance" in sys.argv:
        window.stack.set_visible_child_name("performance")
    Gtk.main()


if __name__ == "__main__":
    main()
