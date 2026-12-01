@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

echo ============================================
echo   Raptor 流程图 MCP  安装助手
echo ============================================
echo.

echo [1/3] 检查 Python...
python --version >nul 2>&1
if errorlevel 1 (
    echo.
    echo   没有找到 python 命令。
    echo   请先安装 Python 3.9 或更高版本，安装时勾选 "Add Python to PATH"。
    echo   下载地址： https://www.python.org/downloads/
    echo.
    pause
    exit /b 1
)
for /f "delims=" %%v in ('python --version 2^>^&1') do echo   已找到 %%v

echo.
echo [2/3] 安装 MCP 依赖...
python -m pip install --upgrade "mcp>=1.0" -q
if errorlevel 1 (
    echo   国内网络可能较慢，改用清华镜像重试...
    python -m pip install --upgrade "mcp>=1.0" -q -i https://pypi.tuna.tsinghua.edu.cn/simple
)
if errorlevel 1 (
    echo.
    echo   依赖安装失败，请检查网络后重试。
    pause
    exit /b 1
)
echo   依赖就绪

echo.
echo [3/3] 生成配置...
python make_config.py
if errorlevel 1 (
    echo   配置生成失败。
    pause
    exit /b 1
)

echo.
echo ============================================
echo   安装完成
echo ============================================
echo   下一步：把上面这段 JSON 粘贴到你的 AI 客户端配置里
echo   详细步骤见 使用说明.md
echo.
pause
