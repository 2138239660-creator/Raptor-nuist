<div align="center"><sub>nuist老陶学长：别的不用看，把这个项目链接丢给豆包电脑版，告诉她帮我安装这个项目，并教我怎么用。就可以了</sub></div>

<div align="center">

# Raptor-nuist

**让 AI 直接帮你生成 Raptor 流程图作业文件**

把「拖框、连线、填字」的重复劳动交给 AI，你只管把题目贴过去。

[![Platform](https://img.shields.io/badge/platform-Windows-0078D6?logo=windows)](https://www.microsoft.com/windows)
[![Python](https://img.shields.io/badge/python-3.9%2B-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![MCP](https://img.shields.io/badge/MCP-1.29-6E4AFF)](https://modelcontextprotocol.io/)
[![Raptor](https://img.shields.io/badge/Raptor-4.0.5-2E8B57)](http://raptor.martincarlisle.com/)
[![License](https://img.shields.io/badge/license-MIT-orange)](LICENSE)

</div>

---

## 这是什么

Raptor 是程序设计课上常用的流程图工具。但它的 `.rap` 文件**不是文本**，而是一堆二进制数据——所以你没法像写代码一样「写」出一道题，只能老老实实在界面里拖框。

这个项目把 `.rap` 的文件格式拆开看懂了，做成一个 **MCP 服务**：任何支持 MCP 的 AI 客户端接上它，就能用自然语言直接生成 `.rap` 文件，还能自动跑一遍验证结果对不对。

![效果演示](docs/demo.png)

## 为什么做这个

| | 手动做 | 用这个工具 |
|---|---|---|
| 一道题耗时 | 10~15 分钟 | 几十秒 |
| 容易出错 | 连线连错、变量名打错 | 由程序拼装，结构不会错 |
| 验证结果 | 手动点运行、手动输入 | 自动跑，直接告诉你输出 |
| 批量做 | 一题一题熬 | 一次给一整个题目文档 |

## 核心特性

- **真·原生文件** —— 通过反射调用 Raptor 自己的类来拼装符号树，生成的文件和手动拖出来的**完全等价**，不是伪造格式
- **生成即可运行** —— 内置命令行运行器，自动处理弹窗、抓取输出，形成「生成 → 验证」闭环
- **自带避坑指南** —— 把实测踩到的三个 Raptor 陷阱写进 `rap_guide` 工具，任何 AI 接入后都不会重蹈覆辙
- **零侵入** —— 不修改 Raptor 本体，不改注册表，不动你的原有作业文件
- **支持主流客户端** —— Claude Desktop、Cursor、Cline、Cherry Studio 等任何 MCP 客户端

## 快速开始

### 环境要求

- Windows（Raptor 本体只支持 Windows）
- 已安装 [Raptor](http://raptor.martincarlisle.com/)
- Python 3.9 及以上（[下载](https://www.python.org/downloads/)，安装时勾选 `Add Python to PATH`）

### 三步装好

```bash
# 1. 克隆或下载本项目
git clone https://github.com/2138239660-creator/Raptor-nuist.git
cd Raptor-nuist
```

```text
# 2. 双击运行
安装.bat
```

它会自动检查 Python、安装 MCP 依赖、找到你电脑上的 Raptor，并打印一段配置 JSON。

```text
# 3. 把那段 JSON 粘进 AI 客户端的 MCP 配置，重启客户端
```

看到工具列表里出现 `rap_guide`、`rap_generate`、`rap_check`、`rap_info` 就成功了。

### 客户端配置位置

| 客户端 | 配置文件 |
|---|---|
| Claude Desktop | `%APPDATA%\Claude\claude_desktop_config.json` |
| Cursor | `%USERPROFILE%\.cursor\mcp.json` |
| Cline | 设置 → MCP Servers → Configure |

配置长这样（路径以你机器实际为准）：

```json
{
  "mcpServers": {
    "raptor": {
      "command": "C:\\Users\\你的用户名\\AppData\\Local\\Programs\\Python\\Python314\\python.exe",
      "args": ["D:\\Raptor-nuist\\server.py"],
      "env": { "PYTHONIOENCODING": "utf-8" }
    }
  }
}
```

## 怎么用
把这个项目链接丢给豆包电脑版，告诉她帮我安装这个项目，并教我如何使用

装好之后直接用中文提需求：

> 帮我做一道 Raptor 题：输入一个数，输出它的绝对值。

> 求 1 到 100 的奇数和与偶数和，生成后跑一下验证。

AI 会自己走完「读语法 → 生成 → 运行验证 → 报结果」。

想精确控制，也可以直接给它 DSL：

> 用 rap_generate，dsl 用 ["I x","F x>=0","O x","E","O -x","X"]

## 工具说明

| 工具 | 作用 | 参数 |
|---|---|---|
| `rap_guide` | 查询 DSL 语法和已知陷阱 | 无 |
| `rap_generate` | 生成 `.rap` 文件 | `dsl`、`file_name` |
| `rap_check` | 运行并返回实际输出 | `rap_path`、`inputs` |
| `rap_info` | 查看文件信息 | `rap_path` |

## DSL 语法

每条指令一行，按顺序生成流程图：

| 指令 | 含义 | 示例 |
|---|---|---|
| `A <语句>` | 赋值 | `A x:=1`　`A sum:=sum+i` |
| `I <变量>` | 输入 | `I x` |
| `O <表达式>` | 输出 | `O x`　`O "结果"`　`O max(a,b)` |
| `F <条件>` | 判断（可跟 `E` 做否则分支） | `F x>=0` |
| `L <条件>` | 循环（循环体写在 `L` 和 `X` 之间） | `L i>100` |
| `E` | else 分支 | — |
| `X` | 结束判断 / 循环 | — |

完整例子——求 1 到 10 的和：

```text
A i:=1
A sum:=0
L i>10
A sum:=sum+i
A i:=i+1
X
O sum
```

## 三个必须知道的坑

开发和实测过程中被这三个问题坑了不少次，现在都写进了 `rap_guide`：

1. **变量不要叫 `max` / `min` / `floor`** —— 会和内置函数撞名，结果静默算错。要存最大值用 `mx`。
2. **字符串比较两边的必须都是下标形式** —— `s[i]` 可以，写成变量名或 `"0"` 这样的常量会让整个文件读不进去。
3. **循环条件是「退出条件」** —— `L i>10` 表示 i 大于 10 时跳出，不是继续。

另外还有一个结构性问题：**分支和循环体的末端必须挂父节点**，否则运行时抛出
`I have no successor or parent!`。生成器已经统一处理，手写 DSL 不用管。

## 工作原理

一句话：**`.rap` 不是文本，是 .NET 的 `BinaryFormatter` 序列化流。**

具体流程：

```
DSL 文本
   ↓ 解析成符号树
raptor.Oval / Rectangle / Loop / IF_Control / Parallelogram
   ↓ 反射调用 Raptor 自己的构造函数
按 Raptor 源码里的存档顺序序列化
   ↓
合法的 .rap 文件（版本 17，布局可被 Raptor 重排）
```

关键点：

- 文件格式是从 [Raptor 源码](https://github.com/TheFern2/raptor) 里的 `Visual_Flow_Form.Save` 逆出来的
- 符号文本不需要预存解析树 —— Raptor 打开文件时会在各符号的反序列化构造函数里自动重新解析
- `rap_check` 用的是 Raptor 自带的命令行模式 `raptor.exe file.rap /run in.txt out.txt`

## 项目结构

```
Raptor-nuist/
├── README.md
├── 使用说明.md          详细图文说明
├── 安装.bat             一键安装
├── server.py            MCP 服务主体
├── make_config.py       生成客户端配置
├── core/
│   ├── gen_rap.ps1      DSL → .rap 生成器
│   └── run_rap.ps1      运行并抓取输出
└── docs/
    └── demo.png
```

## 常见问题

<details>
<summary><b>提示「没找到 Raptor」</b></summary>

把 `raptor.exe` 的完整路径写进项目根目录的 `raptor_path.txt`，一行，只写路径不加引号。
或者设置环境变量 `RAPTOR_EXE`。
</details>

<details>
<summary><b>打开生成的 .rap 弹「切换至中级模式」</b></summary>

这不是报错，是 Raptor 的模式提示。点确定即可。
想以后不再弹，在 Raptor 菜单「模式」里改成「中级」。
</details>

<details>
<summary><b>rap_check 说输出为空</b></summary>

大概率某个框里的语句语法不对。看返回里有没有
`Unknown error: xxx is not recognized`，那句话就是写错的框。
</details>

<details>
<summary><b>第一次调用有点慢</b></summary>

正常。每次调用要启动一次 PowerShell 并加载 Raptor 组件：生成约 0.4 秒，运行验证约 3~5 秒。
</details>

<details>
<summary><b>能生成带子图 / 过程调用的流程图吗</b></summary>

目前支持顺序、判断、循环、输入输出五种基本符号。子图（Procedure）和调用符号还没做进去，
欢迎提 PR。
</details>

## 已知限制

- 仅支持 Windows（Raptor 本体限制）
- 只生成 `Subchart` 类型的单页流程图，不含 UML / 面向对象模式
- 生成时统一使用版本 17 格式，Raptor 打开时可能提示切换模式（不影响使用）

## 致谢

- [Raptor](http://raptor.martincarlisle.com/) —— Martin C. Carlisle 等人开发的教学工具
- [TheFern2/raptor](https://github.com/TheFern2/raptor) —— Raptor 源码归档，文件格式的解锁全靠它
- [Model Context Protocol](https://modelcontextprotocol.io/) —— 让工具能被任意 AI 客户端调用

## License

[MIT](LICENSE)

---

<div align="center">

如果这个项目帮你省下了几个熬夜拖框的晚上，点个 ⭐ 吧。

</div>
