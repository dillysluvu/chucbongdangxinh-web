"""Chạy máy chủ nội bộ nhẹ nhàng và tự mở trình duyệt để chỉnh 3 hộp quà."""
import functools
import http.server
import socketserver
import sys
import threading
import webbrowser
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except OSError:
        pass

DEFAULT_PORT = 8000
MAX_PORT_TRIES = 15
ROOT = Path(__file__).resolve().parent


def start_server() -> None:
    """Tìm cổng trống từ 8000..8014 và khởi động máy chủ HTTP tĩnh."""
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(ROOT))
    socketserver.TCPServer.allow_reuse_address = True

    httpd = None
    chosen_port = DEFAULT_PORT
    last_error = None

    for offset in range(MAX_PORT_TRIES):
        port = DEFAULT_PORT + offset
        try:
            httpd = socketserver.TCPServer(("127.0.0.1", port), handler)
            chosen_port = port
            break
        except OSError as exc:
            last_error = exc

    if httpd is None:
        print(f"Không tìm được cổng trống trong khoảng {DEFAULT_PORT}-{DEFAULT_PORT + MAX_PORT_TRIES - 1}: {last_error}")
        return

    with httpd:
        url_index = f"http://127.0.0.1:{chosen_port}/index.html"
        url_settings = f"http://127.0.0.1:{chosen_port}/settings.html"
        print("======================================================")
        print(f"  Xem thiệp quà tặng : {url_index}")
        print(f"  Trang cài đặt quà  : {url_settings}")
        print("  Nhấn Ctrl+C trong cửa sổ này để dừng máy chủ.")
        print("======================================================")
        threading.Timer(0.6, lambda: webbrowser.open(url_settings)).start()
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nĐã dừng máy chủ nội bộ.")


if __name__ == "__main__":
    start_server()
