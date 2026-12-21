#!/usr/bin/env python3
"""Fixture-only PDF IPC/CPU bounds and patch idempotence, no VM boot needed."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("pdf_runtime", root / "scripts/optimize-pdf-runtime.py")
optimizer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(optimizer)
fixture = '''var lines = [], terminal_height = 2, terminal_lines = ["", ""];
var terminal_rendered = [null, null], terminal_dirty = 0;
var vm_serial_seen = true, vm_boot_complete = false, vm_started_at = 0, total_instrs = 0, last_updated = 0;
var vm_serial_tail = "";
var input_bytes = "", input_timers = [];
function set_interval(callback, interval) { input_timers.push(callback); }
function queue_console_text(text) { input_bytes += text; }
function key_pressed(text) { queue_console_text(text); }
function serial_button(key) {
  queue_console_text(key === "Backspace" ? "\\x7f" : key === "Enter" ? "\\r" : key);
}
function button_down(key_str) {
  serial_button(key_str);
}
set_interval(() => {
  globalThis.getField("key_input").value = "Type here for keyboard inputs.";
}, 1000)
function print_msg(msg) {
  globalThis.getField("console_0").value = msg;
}
function render_terminal() {
  globalThis.getField("field_0").value = terminal_lines[0];
}
function terminal_write(str, serial_output = false) { // OOONANA_SERIAL_TERMINAL
  let saw_newline = str.includes("\\n");
  terminal_lines[0] += str;
  terminal_dirty += str.length;
  if (saw_newline || terminal_dirty > 0) {
    render_terminal(); // old immediate renderer
    terminal_dirty = 0;
  }
}
function machine_tick(m_ptr) {
  total_instrs += _virt_machine_run(m_ptr);
}
'''
with tempfile.TemporaryDirectory() as temporary:
    path = Path(temporary) / "runtime.js"
    path.write_text(fixture)
    optimizer.optimize(path)
    first = path.read_text()
    assert "Type here for keyboard inputs." not in first
    optimizer.optimize(path)
    assert first == path.read_text(), "Optimization not idempotent"
    checks = '''
let calls = 0, writes = 0, lookups = 0, clock = 100;
Date.now = () => clock;
globalThis.getField = name => {
  lookups++;
  if (name.startsWith("console_")) throw Error("Hidden loader IPC");
  return {set value(text) { writes++; }};
};
globalThis._virt_machine_run = () => { calls++; return 1; };
for (let i = 0; i < 1000; i++) terminal_write("x", true);
if (writes) throw Error("Per-character repaint remains");
machine_tick(0);
if (calls !== 32 || writes !== 2 || lookups !== 2) throw Error("Batch bounds/cache failed");
terminal_write("y", true);
clock += 25; machine_tick(0);
if (writes !== 2) throw Error("Paint throttle failed");
clock += 25; machine_tick(0);
if (writes !== 3 || lookups !== 2) throw Error("Dirty-row cache failed");
for (let i = 0; i < 100; i++) print_msg("diagnostic");
if (lines.length !== 25 || writes !== 3) throw Error("Loader bound failed");
calls = 0;
globalThis._virt_machine_run = () => { calls++; clock += 5; return 1; };
machine_tick(0);
if (calls !== 3) throw Error("CPU wall-time bound failed");
let edit = "echo abcX";
let focus = "input";
let input = {value: edit, setFocus() { focus = "input"; }};
let run = {setFocus() { focus = "run"; input.value = edit; }};
let enterTimers = [];
globalThis.getField = name => name === "key_input" ? input : run;
globalThis.app = {
  setTimeOut(action) { enterTimers.push(action); return {}; },
};
if (input_timers.length) throw Error("Input-reset timer remains");
pdf_key_input({willCommit: false, value: "echo abcX", change: "", selStart: 8, selEnd: 9});
if (input_bytes !== "\\x7f") throw Error("Native Backspace ignored");
input_bytes = "";
pdf_key_input({willCommit: true, keyDown: true, change: "", selStart: 0, selEnd: 0});
if (input_bytes) throw Error("Commit duplicated input");
pdf_key_input({willCommit: false, value: "echo abcX", change: "Z", selStart: 7, selEnd: 9});
if (input_bytes !== "\\x7f\\x7fZ") throw Error("Tail selection replacement failed");
input_bytes = "";
pdf_key_input({keyDown: true, value: "abc", change: "", selStart: 3, selEnd: 4});
pdf_key_input({keyDown: true, value: "abc", change: "", selStart: -1, selEnd: 0});
if (input_bytes || enterTimers.length) throw Error("Boundary delete/backspace changed or submitted input");
pdf_key_input({willCommit: false, value: "aXbc", change: "", selStart: 1, selEnd: 2});
if (input_bytes !== "\\x1b[F\\x1b[D\\x1b[D\\x7f\\x1b[F") throw Error("Middle edit positioning failed");
input_bytes = "";
button_down("Backspace");
if (input_bytes !== "\\x7f" || input.value !== "echo abc") throw Error("Virtual Backspace failed");
button_down("Enter");
if (input_bytes !== "\\x7f\\r" || input.value !== "") throw Error("Virtual Enter failed");
input_bytes = "";
pdf_key_input({keyDown: true, value: "echo", change: "", selStart: 4, selEnd: 4});
if (input_bytes || enterTimers.length !== 1) throw Error("Return must wait for the native edit");
edit = "echo";  // No newline committed. Never run the command.
eval(enterTimers.shift());
if (input_bytes || input.value !== "echo" || focus !== "input")
  throw Error("False keyboard submission changed the draft");
pdf_key_input({keyDown: true, value: "echo", change: "", selStart: 2, selEnd: 2});
edit = "ec\\r\\nho";
eval(enterTimers.shift());
if (input_bytes !== "\\r" || input.value !== "" || focus !== "input")
  throw Error("Native Return failed to submit, clear and restore focus");
let ui = {speed_indicator: {value: ""}, key_status: {value: ""}};
globalThis.getField = name => ui[name];
clock = 5000; machine_tick(0);
if (!ui.speed_indicator.value.startsWith("Boot: 5s") ||
    ui.key_status.value !== "Kernel starting") throw Error("Serial warning froze heartbeat");
vm_serial_tail = "PDF boot: mounting RAM filesystems";
if (pdf_boot_status(5100) !== "Mounting RAM filesystems") throw Error("Mount milestone missing");
vm_serial_tail = "PDF boot: preparing shell session";
if (pdf_boot_status(5300) !== "Preparing shell session") throw Error("Shell preparation milestone missing");
if (!pdf_boot_status(130000).startsWith("No boot output")) throw Error("Stall recovery missing");
vm_boot_complete = true; clock = 7000; machine_tick(0);
if (!ui.speed_indicator.value.startsWith("Speed:") ||
    ui.key_status.value !== "Shell ready") throw Error("Ready status missing");
vm_serial_seen = false;
terminal_lines[1] = "Booting kernel... 13s";
terminal_write("kernel warning", true);
if (terminal_lines[1].includes("13s")) throw Error("Obsolete boot row remains");
console.log("ok pdf-runtime: stable input, Enter, Backspace, batched fields, 20Hz paint, CPU bounds, idempotence");
'''
    subprocess.run(["node", "-e", first + checks], check=True)
