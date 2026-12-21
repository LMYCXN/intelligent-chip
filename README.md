# Tang Primer 25K 上的 E203 Canny 边缘检测加速器

本项目计划在 Tang Primer 25K 上运行 Hummingbird E203，通过 ICB 总线接入 Canny 加速器。电脑经串口发送 512 × 512 灰度图，板端完成边缘检测、计时并回传二值图。目标是每帧边缘检测耗时不超过 40 ms。

**当前可运行 E04 基准仿真、图像转换和虚拟串口测试。** 实板已通过 JTAG 识别并成功加载 SRAM 配置。串口回环尚未通过，整帧存储、Canny 硬件和性能计数器仍待实现。

## 快速开始

以下命令均在仓库根目录执行。电脑端测试无需开发板，建议使用 Python 3.12 和独立虚拟环境。

```bash
python -m pip install Pillow pyserial
python -m unittest discover -s pc -v
python pc/uart.py loop:// loopback
```

Windows 下会跳过依赖 Linux 伪终端的四项测试。在 Linux 或 WSL 中安装相同依赖后可运行完整测试。软件回环成功时会打印 `PASS loopback`。

### 准备图像

将任意输入照片保存为 `input.png`，执行以下命令生成灰度数据并还原预览图。工具按 EXIF 方向转正，等比例缩放后居中裁剪。输出文件须使用未占用的文件名。

```bash
python pc/frame.py prepare input.png input.bin
python pc/frame.py gray input.bin preview.png
```

### 串口数据格式

电脑端暂按 115200 波特率、8N1、无流控传输。串口只传原始数据，CRC32 打印在本地终端。板端固件接入前，双方还需确认帧同步和存储方式。

| 方向 | 数据格式 | 每帧字节数 |
| --- | --- | ---: |
| 电脑 → 开发板 | 逐行排列，每像素 8 位灰度 | 262144 |
| 开发板 → 电脑 | 每像素 1 位，字节高位在左，1 表示白色 | 32768 |

板端固件支持整帧收发后，可用以下命令发送原图并保存结果。将 `COM7` 换成实际的 UART 端口。已有二值结果文件时可直接执行最后一行。

```bash
python -m serial.tools.list_ports -v
python pc/uart.py COM7 exchange input.bin result.bin
python pc/frame.py edges result.bin result.png
```

## E203 基准仿真与构建

[基准工程](baseline/) 实现按键计数和数码管显示，用于验证 E203、ICB 外设和工具链。推荐在 Ubuntu 22.04 或 WSL 中运行。

仅验证 ICB 外设需要 GNU Make 和 Icarus Verilog。运行 SoC 联仿还需要 Python 3 和支持 RV32IMA 的 RISC-V 裸机工具链，默认命令前缀为 `riscv64-unknown-elf-`。

```bash
make -C baseline/sim/e04 rtl
make -C baseline/sim/e04 cosim
```

完整构建使用外部 E04 工程中的交叉编译器和 FPGA 工具。仓库未附带这些工具。将 `E04_SOURCE` 指向包含 `tools/riscv-ubuntu/` 和 `sim/e04/build/fpga-tools/packages/` 的工程目录，后者应提供 YoWASP Yosys、nextpnr-himbaechel-gowin 和 gowin_pack。

```bash
export E04_SOURCE=/path/to/e203_peripheral_example
bash run_e04.sh
python3 pc/check_baseline.py
```

脚本会重建固件和 FPGA 配置，覆盖 `baseline/sim/e04/build/` 中的同名产物及 `logs/` 下的构建日志。检查脚本读取仿真层级与布局布线报告，输出外设实例、剩余 BSRAM 和估算带宽。

## 实板联调

- **串口**　[独立诊断工程](bringup/) 使用 E2 时钟、B3 接收、C3 发送。设置好上述工具路径后执行 `bash bringup/build.sh`，生成 `bringup/build/dock_echo.fs`。当前版本会周期性插入 `0x55`，用于检查发送路径。做逐字节回环前需关闭标记并重新构建。E04 基准顶层未引出 UART。
- **存储**　原图和二值结果合计需要 288 KiB。E04 布局布线后剩余 40 块 BSRAM，理论容量约 90 KiB。板载 NOR Flash 已读出 JEDEC ID，但当前 E04 未接通 QSPI 控制器，地址 `0x10014000` 已分配给显示外设。配置区边界尚未确认，请勿向 Flash 写入图像。
- **验收**　先确认板端时钟和串口发送信号，再验证双向传输及整帧读回。接入加速器后，分别记录算法周期数和串口传输时间。

## 项目文件

| 路径 | 内容 |
| --- | --- |
| [baseline/rtl/](baseline/rtl/) | E203 内核、ICB 外设和板级顶层 |
| [baseline/firmware/](baseline/firmware/) | E04 固件和板级支持代码 |
| [baseline/sim/e04/](baseline/sim/e04/) | 测试台和 Makefile |
| [bringup/](bringup/) | 独立串口诊断逻辑、引脚约束和构建脚本 |
| [pc/](pc/) | 图像转换、串口工具、测试及基准检查 |
| [DEVELOPMENT.md](DEVELOPMENT.md) | 实验结果、排错过程和 AI 使用记录 |

基准工程的许可条款见 [baseline/LICENSE](baseline/LICENSE)。硬件资料可查阅 [Sipeed 开发板说明](https://wiki.sipeed.com/hardware/en/tang/tang-primer-25k/primer-25k.html) 和 [官方 UART 引脚约束](https://github.com/sipeed/TangPrimer-25K-example/blob/main/UART/simple_uart/src/top.cst)。
