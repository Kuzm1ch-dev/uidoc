// Host helpers: open URL in the system browser (Windows ShellExecute).

namespace uidoc;

import std;

extern "shell32" {
    fn ShellExecuteA(hwnd: i64, op: const u8&, file: const u8&,
                     params: i64, dir: i64, show: i32) -> i64;
}

fn open_url(url: const u8[:]) {
    var op: u8[>..] = [];
    var file: u8[>..] = [];
    op.append("open");
    op.push(0);
    file.append(url);
    file.push(0);
    // SW_SHOWNORMAL = 1; NULL params/dir as 0
    let r = ShellExecuteA(0, op[0], file[0], 0, 0, 1);
    // > 32 means success for ShellExecute
    print("[uidoc] open_url ", url, " result=", r);
}
