#!/usr/bin/env python3
"""Bound PDF field IPC and CPU slices without changing guest Linux behavior."""
from pathlib import Path
import re
import sys


def replace_function(source, name, replacement):
    pattern = rf"function {name}\([^\n]*\) \{{.*?\n\}}"
    source, count = re.subn(pattern, lambda _: replacement, source, count=1, flags=re.S)
    if count != 1:
        raise ValueError(f"Missing PDF runtime function: {name}")
    return source


def optimize(path):
    source = Path(path).read_text()
    source, count = re.subn(
        r'set_interval\(\(\) => \{\s*globalThis\.getField\("key_input"\)\.value = "Type here for keyboard inputs\.";\s*\}, 1000\);?',
        "// OOONANA_PDF_STABLE_INPUT: never overwrite editable input on a timer.",
        source, count=1,
    )
    if count != 1 and "OOONANA_PDF_STABLE_INPUT" not in source:
        raise ValueError("Missing PDF input-reset timer patch point")
    source = replace_function(source, "button_down", '''function button_down(key_str) {
  serial_button(key_str);
  if (key_str === "Backspace" || key_str === "Enter") {
    let field = globalThis.getField("key_input");
    let value = String(field.value || "");
    let next = key_str === "Backspace" ? value.slice(0, -1) : "";
    if (next !== value) field.value = next;
  }
}''')
    input_handlers = {
        "pdf_key_input": '''function pdf_key_input(event) {
  // Commit/blur events must not resend text or accidentally execute commands.
  if (event.willCommit) return;
  let value = String(event.value || "");
  let rawStart = Number(event.selStart);
  let rawEnd = Number(event.selEnd);
  // PDFium reports Return as an empty edit at the caret. Backspace and
  // Delete change the raw range even at the beginning or end of the field.
  if (event.keyDown && event.change === "" && Number.isInteger(rawStart) &&
      rawStart === rawEnd && rawStart >= 0 && rawStart <= value.length) {
    pdf_finish_input_enter.expected = value.slice(0, rawStart) + "\\r\\n" + value.slice(rawStart);
    if (!pdf_finish_input_enter.timer)
      pdf_finish_input_enter.timer = app.setTimeOut("pdf_finish_input_enter()", 1);
    return;
  }
  let start = Math.max(0, Math.min(value.length, rawStart || 0));
  let end = Math.max(start, Math.min(value.length, rawEnd || 0));
  if (start === end && !event.change) return;
  let left = value.length - end;
  // Guest stays at end after native edits; move to selected range if needed.
  if (left) queue_console_text("\\x1b[F" + "\\x1b[D".repeat(left));
  let removed = end - start;
  if (removed) queue_console_text("\\x7f".repeat(removed));
  if (event.change) key_pressed(event.change);
  if (left) queue_console_text("\\x1b[F");
}''',
        "pdf_finish_input_enter": '''function pdf_finish_input_enter() {
  let expected = pdf_finish_input_enter.expected;
  pdf_finish_input_enter.timer = null;
  pdf_finish_input_enter.expected = null;
  let field = globalThis.getField("key_input");
  // Chromium keeps the live edit separate from the field value until blur.
  // Let the native Return land, verify it, then clear and restore focus.
  globalThis.getField("command_enter").setFocus();
  if (field.value === expected) button_down("Enter");
  field.setFocus();
}''',
    }
    for name, handler in input_handlers.items():
        if f"function {name}(" in source:
            source = replace_function(source, name, handler)
        else:
            source += "\n" + handler + "\n"
    source = replace_function(source, "print_msg", '''function print_msg(msg) {
  // Diagnostics stay bounded in memory; no invisible AcroForm repaint IPC.
  lines.push("" + msg);
  if (lines.length > 25) lines.shift();
}''')
    source = replace_function(source, "render_terminal", '''function render_terminal() {
  // OOONANA_PDF_RENDER_CACHE: resolve each terminal widget only once.
  if (typeof terminal_fields === "undefined") terminal_fields = [];
  for (let row = 0; row < terminal_height; row++) {
    if (terminal_rendered[row] === terminal_lines[row]) continue;
    if (!terminal_fields[row])
      terminal_fields[row] = globalThis.getField("field_" + (terminal_height-row-1));
    terminal_fields[row].value = terminal_lines[row];
    terminal_rendered[row] = terminal_lines[row];
  }
}''')
    # Keep parser/serial semantics; only defer painting until bounded VM tick.
    write = re.search(r"function terminal_write\([^\n]*\).*?\n\}", source, re.S)
    if not write:
        raise ValueError("Missing PDF serial parser")
    body, count = re.subn(
        r"  if \(saw_newline[^\n]*\n    render_terminal\(\);[^\n]*\n    terminal_dirty = 0;\n  \}",
        "  // OOONANA_PDF_DEFERRED_RENDER / OOONANA_TERMINAL_RENDER_BATCH: paint on tick.",
        write.group(), count=1,
    )
    if "OOONANA_PDF_SERIAL_HANDOFF" not in body:
        body, handoff_count = re.subn(r"(function terminal_write\([^\n]*\) \{[^\n]*\n)",
            lambda match: match.group(1) + '''  // OOONANA_PDF_SERIAL_HANDOFF: do not leave an obsolete elapsed row.
  if (serial_output && !vm_serial_seen && terminal_lines[1].startsWith("Booting kernel...")) {
    terminal_lines[1] = "Kernel starting; live boot status above";
    terminal_dirty++;
  }
''', body, count=1)
        if handoff_count != 1:
            raise ValueError("PDF serial handoff patch point missing")
    if count != 1 and "OOONANA_PDF_DEFERRED_RENDER" not in body:
        raise ValueError("PDF per-character render patch point missing")
    source = source[:write.start()] + body + source[write.end():]
    source = replace_function(source, "machine_tick", '''function machine_tick(m_ptr) {
  // OOONANA_VM_BATCH / OOONANA_BOOT_HEARTBEAT: retain upstream patch sentinels.
  // OOONANA_PDF_BOUNDED_SLICE: reduce timer round trips without long UI stalls.
  let deadline = Date.now() + 12;
  for (let batch = 0; batch < 32; batch++) {
    let instructions = _virt_machine_run(m_ptr);
    total_instrs += instructions;
    if (!instructions || Date.now() >= deadline) break;
  }
  let now = Date.now();
  if (typeof terminal_last_paint === "undefined") terminal_last_paint = 0;
  if (terminal_dirty && now - terminal_last_paint >= 50) {
    render_terminal();
    terminal_dirty = 0;
    terminal_last_paint = now;
  }
  let interval = now - last_updated;
  if (interval > 1000) {
    let k_ips = Math.round(total_instrs / (interval / 1000) / 1000);
    if (typeof speed_field === "undefined")
      speed_field = globalThis.getField("speed_indicator");
    let elapsed = Math.max(0, Math.round((now-vm_started_at)/1000));
    // Kernel warnings must not freeze perceived progress at first serial byte.
    speed_field.value = vm_boot_complete ? `Speed: ${k_ips} kIPS`
      : `Boot: ${elapsed}s | ${k_ips} kIPS`;
    if (typeof boot_status_field === "undefined")
      boot_status_field = globalThis.getField("key_status");
    let status = pdf_boot_status(now);
    if (boot_status_field.value !== status) boot_status_field.value = status;
    if (!vm_serial_seen) {
      terminal_lines[1] = `Booting kernel... ${Math.round((now-vm_started_at)/1000)}s | ${k_ips} kIPS`;
      terminal_dirty = terminal_width;
    }
    total_instrs = 0;
    last_updated = now;
  }
}''')
    boot_status = '''function pdf_boot_status(now) {
  if (vm_boot_complete) return "Shell ready";
  const tail = vm_serial_tail;
  const state = pdf_boot_status;
  if (state.lastOutput === undefined) {
    state.lastOutput = vm_started_at;
    state.phase = 0;
    state.tail = "";
  }
  if (tail !== state.tail) {
    state.tail = tail;
    state.lastOutput = now;
  }
  if (/PDF boot failed:|Kernel panic/i.test(tail)) state.failed = true;
  if (state.failed) return "Linux boot failed. Reopen PDF to retry.";
  if (now - state.lastOutput >= 120000) return "No boot output for 2 min. Reopen PDF to retry.";
  if (vm_serial_seen) state.phase = Math.max(state.phase, 1);
  if (tail.includes("PDF boot: mounting RAM")) state.phase = Math.max(state.phase, 2);
  if (/PDF boot: (preparing shell|loading shell)/.test(tail)) state.phase = Math.max(state.phase, 3);
  if (tail.includes("PDF boot: starting interactive console")) state.phase = 4;
  return ["Starting Linux emulator", "Kernel starting", "Mounting RAM filesystems",
      "Preparing shell session", "Starting interactive console"][state.phase];
}'''
    if "function pdf_boot_status(" in source:
        source = replace_function(source, "pdf_boot_status", boot_status)
    else:
        source += "\n" + boot_status + "\n"
    Path(path).write_text(source)


if __name__ == "__main__":
    optimize(sys.argv[1])
