// Windows subsystem: no console window behind the charm in release builds.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    // Must be first: everything after this can panic, and with
    // panic = "abort" the hook is the only witness.
    luckydangle_lib::install_crash_reporter();
    luckydangle_lib::run()
}
