# -*- coding: utf-8 -*-
"""生成 MCP 客户端配置片段，并把 Raptor 路径记下来。"""
import json
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE))

import server  # noqa: E402  复用其中的 Raptor 探测逻辑


def main() -> int:
    exe = server.find_raptor()
    if exe:
        (BASE / "raptor_path.txt").write_text(exe, encoding="utf-8")
        print(f"   Raptor：{exe}")
    else:
        print("   没有自动找到 Raptor。")
        print(f"   请把 raptor.exe 的完整路径写进这个文件：{BASE / 'raptor_path.txt'}")
        print("   （一行，只写路径，不要加引号）")

    server_py = BASE / "server.py"
    cfg = {
        "mcpServers": {
            "raptor": {
                "command": sys.executable,
                "args": [str(server_py)],
                "env": {"PYTHONIOENCODING": "utf-8"},
            }
        }
    }
    text = json.dumps(cfg, ensure_ascii=False, indent=2)
    (BASE / "config.json").write_text(text, encoding="utf-8")

    print()
    print("   把下面这段 JSON 合并进你的 AI 客户端配置：")
    print()
    print(text)
    print()
    print(f"   同时也保存到了：{BASE / 'config.json'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
