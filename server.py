#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Raptor 流程图 MCP 服务器
=========================
让任意支持 MCP 的 AI 客户端直接生成、校验 Raptor(.rap)流程图。

依赖：Windows + 已安装 Raptor + Python 3.9+ + mcp 包
运行：python server.py        （由 MCP 客户端自动拉起，通常不用手动跑）
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from mcp.server.fastmcp import FastMCP

BASE = Path(__file__).resolve().parent
CORE = BASE / "core"
TMP = BASE / "tmp"
TMP.mkdir(exist_ok=True)

POWERSHELL = r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
if not Path(POWERSHELL).exists():
    POWERSHELL = shutil.which("powershell") or "powershell"

mcp = FastMCP("raptor-flowchart")

# ---------------------------------------------------------------- Raptor 定位

COMMON_PATTERNS = [
    r"D:\program files\Raptor汉化版\Raptor 汉化版\Raptor 汉化版.exe",
    r"C:\Raptor\raptor.exe",
    r"C:\Program Files\Raptor\raptor.exe",
    r"C:\Program Files (x86)\Raptor\raptor.exe",
    r"C:\Raptor\Raptor 汉化版.exe",
]


def _save_exe(path: str) -> str:
    (BASE / "raptor_path.txt").write_text(path, encoding="utf-8")
    return path


def find_raptor() -> str:
    """按 环境变量 -> 配置文件 -> 常见路径 -> 浅层扫描 的顺序找 Raptor 主程序。"""
    env = os.environ.get("RAPTOR_EXE", "").strip().strip('"')
    if env and Path(env).is_file():
        return env

    cfg = BASE / "raptor_path.txt"
    if cfg.is_file():
        p = cfg.read_text(encoding="utf-8").strip()
        if p and Path(p).is_file():
            return p

    for p in COMMON_PATTERNS:
        if Path(p).is_file():
            return _save_exe(p)

    # 浅层扫描（只看两级目录，避免卡死）
    roots = [Path("C:/"), Path("D:/"), Path("E:/")]
    names = ("raptor.exe", "Raptor 汉化版.exe")
    for root in roots:
        if not root.exists():
            continue
        try:
            for entry in root.iterdir():
                if not entry.is_dir():
                    continue
                for nm in names:
                    cand = entry / nm
                    if cand.is_file():
                        return _save_exe(str(cand))
                try:
                    for sub in entry.iterdir():
                        if not sub.is_dir():
                            continue
                        for nm in names:
                            cand = sub / nm
                            if cand.is_file():
                                return _save_exe(str(cand))
                except OSError:
                    pass
        except OSError:
            pass
    return ""


RAPTOR_EXE = find_raptor()

# ---------------------------------------------------------------- 底层调用


def _run_ps(script: str, job: dict, timeout: int = 120) -> dict:
    """把 job 写成临时 JSON，调用 PowerShell 脚本，从结果文件读回结构。"""
    if not RAPTOR_EXE:
        return {"ok": False, "error": "没找到 Raptor。请把 raptor.exe 的完整路径写进 "
                                      f"{BASE / 'raptor_path.txt'}，或设置环境变量 RAPTOR_EXE。"}

    fd, job_path = tempfile.mkstemp(suffix=".json", dir=str(TMP))
    os.close(fd)
    result_path = job_path + ".result"
    job.setdefault("exe", RAPTOR_EXE)
    Path(job_path).write_text(json.dumps(job, ensure_ascii=False), encoding="utf-8")

    try:
        proc = subprocess.run(
            [POWERSHELL, "-NoProfile", "-ExecutionPolicy", "Bypass",
             "-File", str(CORE / script), "-Job", job_path],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
        if os.path.exists(result_path):
            raw = Path(result_path).read_text(encoding="utf-8")
            return json.loads(raw)
        err = (proc.stderr or proc.stdout or "脚本没有产出结果").strip()
        return {"ok": False, "error": err[:2000]}
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "调用 Raptor 超时"}
    except json.JSONDecodeError as exc:
        return {"ok": False, "error": f"结果解析失败：{exc}"}
    finally:
        for p in (job_path, result_path):
            try:
                os.remove(p)
            except OSError:
                pass


def _safe_name(name: str) -> str:
    keep = "-_.() abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    cleaned = "".join(c for c in name if c in keep).strip().replace(" ", "_")
    return cleaned or "program"


# ---------------------------------------------------------------- 工具

GUIDE = """# Raptor 流程图生成器 —— 用法与语法说明

## DSL 指令（每行一条，按顺序生成流程图）

    A <语句>     赋值，例如  A x:=1        A sum:=sum+i
    I <变量>     输入，例如  I x           I n
    O <表达式>   输出，例如  O x           O "结果是"  O max(a,b)
    F <条件>     IF 判断（后面可跟 E 作为否则分支）
    L <条件>     Loop 循环（循环体写在 L 与 X 之间）
    E            else 分支（只在 F 之后用）
    X            结束 F / L 块，必须配对

## 完整例子：求 1~10 的和

    A i:=1
    A sum:=0
    L i>10
    A sum:=sum+i
    A i:=i+1
    X
    O sum

## 三个必须避开的坑（踩过）

1. 变量名不要用 max、min、floor 等内置函数名，会和函数冲突导致结果错误。
   要表达"最大值"用 mx。
2. 字符串取字符要写成 s[i] 这种下标形式。在 if 条件里比较字符串时，
   两边都必须是下标形式，写成变量名或 "0" 这样的常量会让文件读不进去。
3. 循环结束条件写在 L 后面，是"退出条件"：条件为真时跳出。
   例如 i 从 1 数到 10，写 L i>10。

## 输出结果查看

生成后调用 rap_check 跑一遍，比对实际输出是否符合预期。
"""


@mcp.tool()
def rap_guide() -> str:
    """查询 Raptor 流程图 DSL 的语法规则和已知陷阱。生成之前先读一遍。"""
    status = f"已找到 Raptor：{RAPTOR_EXE}" if RAPTOR_EXE else \
             "未找到 Raptor，请把 raptor.exe 路径写进 raptor_path.txt 或设置环境变量 RAPTOR_EXE"
    return f"{GUIDE}\n## 当前环境\n\n{status}\n"


@mcp.tool()
def rap_generate(dsl: list[str], file_name: str = "program") -> str:
    """根据 DSL 生成一个 Raptor 流程图文件(.rap)。

    参数:
        dsl: DSL 指令列表，每项一行，例如 ["A x:=1", "O x"]
        file_name: 输出文件名（不带扩展名），默认 program

    返回生成文件的完整路径和大小。生成后建议用 rap_check 跑一遍验证。
    """
    if not dsl:
        return "错误：dsl 为空"
    out_dir = BASE / "output"
    out_dir.mkdir(exist_ok=True)
    out_path = out_dir / (_safe_name(file_name) + ".rap")

    res = _run_ps("gen_rap.ps1", {"out": str(out_path), "dsl": dsl})
    if not res.get("ok"):
        return f"生成失败：{res.get('error')}"
    return (f"已生成：{res['path']}\n"
            f"大小：{res.get('bytes', 0)} 字节\n"
            f"共 {len(dsl)} 条指令")


@mcp.tool()
def rap_check(rap_path: str, inputs: list[str] = []) -> str:
    """运行一个 .rap 文件并返回它的实际输出，用来验证逻辑是否正确。

    参数:
        rap_path: .rap 文件路径（可以是 rap_generate 返回的路径）
        inputs: 程序运行需要的输入值列表，按输入顺序给出，例如 ["-7"]

    返回程序的标准输出、弹窗信息和是否正常结束。
    """
    p = Path(rap_path)
    if not p.is_file():
        return f"错误：文件不存在 {rap_path}"

    in_file = TMP / (p.stem + "_in.txt")
    out_file = TMP / (p.stem + "_out.txt")
    in_file.write_text("\r\n".join(str(x) for x in inputs), encoding="ascii", errors="ignore")

    res = _run_ps("run_rap.ps1", {
        "rap": str(p),
        "input": str(in_file),
        "out": str(out_file),
        "timeout": 25,
    }, timeout=180)

    if not res.get("ok"):
        return f"运行失败：{res.get('error')}"

    dialogs = [d for d in res.get("dialogs", []) if d]
    noise = [d for d in dialogs if "中级模式" not in d and "专家" not in d and "UML" not in d]
    body = (res.get("output") or "").strip()

    lines = []
    lines.append("运行结束" if res.get("exited") else "运行超时（可能死循环）")
    if body:
        lines.append("输出：\n" + body)
    else:
        lines.append("输出：（空，程序没有输出任何内容）")
    if noise:
        lines.append("注意，出现了非预期的弹窗：" + " | ".join(noise))
    return "\n".join(lines)


@mcp.tool()
def rap_info(rap_path: str) -> str:
    """查看一个 .rap 文件的基本信息（大小、修改时间），确认文件确实已生成。

    参数:
        rap_path: .rap 文件路径
    """
    import datetime
    p = Path(rap_path)
    if not p.is_file():
        return f"错误：文件不存在 {rap_path}"
    st = p.stat()
    ts = datetime.datetime.fromtimestamp(st.st_mtime).strftime("%Y-%m-%d %H:%M:%S")
    return (f"文件：{p}\n大小：{st.st_size} 字节\n修改时间：{ts}\n"
            f"提示：用 Raptor 打开可以看到具体图形结构。")


if __name__ == "__main__":
    mcp.run()
