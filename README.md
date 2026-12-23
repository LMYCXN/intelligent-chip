# Tang Primer 25K 上的 E203 Canny 边缘检测加速器

本项目在 Tang Primer 25K 上运行 Hummingbird E203，通过 ICB 总线接入 Canny 加速器。电脑经串口发送 512 × 512 灰度图，板端完成边缘检测、计时并回传二值图。

**2026 年 12 月 23 日实板连续三帧通过。** COM7 使用 115200 波特率、8N1。三张图共 786432 个像素，实板回传与 NumPy 参考逐像素一致，CRC32 均匹配。

| 样例 | 实测周期数 | 累计提交时间 | 差异像素 |
| --- | ---: | ---: | ---: |
| noise | 494176 | 19.76704 ms | 0 |
| step | 543451 | 21.73804 ms | 0 |
| photo | 937621 | 37.50484 ms | 0 |

三帧平均 26.33664 ms，均低于 40 ms。此前单独测试的 noise 也通过，未重复计入平均值。固件以 25 MHz 换算 32 次 submit 的 mcycle 差值，包括 CPU 向外设搬运和等待，排除串口传输、CRC 和结果回读。原图分 16 行一块存入 DTCM，结果由加速器保存并顺序读出。整帧驻留与计时范围需按课程要求确认。

原始回传、照片和验收套件仅保存在本地。持有 `results/2026-12-23/` 归档时，安装 NumPy 和 Pillow 后，在仓库根目录执行 `python -B results/2026-12-23/verify.py` 可离线复核两轮回传。

已完成整帧离线联仿、布局布线、时序检查和配置打包。布线后 clk_soc 估算上限 28.38 MHz，目标 25 MHz。启用 `CNY_UART` 后，o5 连接 Canny，UART0 固定使用 B3 和 C3，旁路通用 GPIO。默认构建保留 E04 数码管实验。本版本含 AI 生成的核心 RTL 和测试代码，课程对小组独立设计与验证的要求仍需单独落实。

本机构建产物位于 `software/build/ready/canny_25k.fs` 和 `software/build/canny_25k.zip`。解压后执行 `python acceptance.py` 可离线校验，不会打开串口。详见[验收说明](software/BOARD.md)。生成文件在 Git 忽略目录中，请单独保存。

## 整帧离线仿真

波形和截图在本地生成。安装 GCC、Python 3.10+、Icarus Verilog 和 GTKWave（含 `vcd2fst`）后，运行 `bash software/trace.sh` 可生成 `results/waveforms/noise.fst`。脚本使用随机种子 25 和 C 参考模型生成测试向量，无需下载实板归档。

在本地生成的波形报告中，图 03 至 05 按同一像素对齐高斯、Sobel 和非极大值抑制，图 09 至 11 展示连通扫描及完成条件，图 12 展示 ICB 响应背压。该测试由测试台直接驱动外设，计时与实板固件的 mcycle 统计范围不同。

在 Ubuntu 22.04 或 WSL 的仓库根目录执行。需要下文的 RISC-V 工具链、GCC、G++、Make、Python 3.10+、Icarus Verilog 和 Verilator（本次使用 4.038）。以下命令不会打开串口或烧写开发板。

```bash
bash software/full.sh noise
bash software/icb.sh step abrupt noise
bash software/sim.sh
bash software/pins.sh noise
```

第一条运行 E203 真实固件和加速器，使用 UART 寄存器模型加速整帧收发。第二条逐字比对 RTL 并保存 VCD。第三条在 115200 波特率下验证帧头和异常块号。第四条使用真实 UART RTL 在加速波特率下逐位传输整帧。详见[仿真说明与计时范围](software/README.md)。

## 离线跑一张图

在 Ubuntu 或 WSL 的仓库根目录运行。构建使用下文的 E04 交叉工具链和本机 GCC。图像处理需要 Pillow，比对需要 NumPy。输入为已有照片，输出路径应未占用。

```bash
bash software/build.sh
python3 pc/frame.py prepare input.png input.bin
python3 pc/canny.py --model software/build/model input.bin result.bin
python3 pc/frame.py edges result.bin result.png
python3 pc/reference.py input.bin result.bin
python3 pc/test_canny.py -v
bash software/sim.sh
```

图像转换和 NumPy 比对也可以在 Windows 运行。软件模型在电脑内存中保存整帧，固件只缓存 16 行。两端协议、计时和寄存器见[接入说明](software/README.md)。

## 快速开始

以下命令均在仓库根目录执行。电脑端测试无需开发板，建议使用 Python 3.12 和独立虚拟环境。

```bash
python -m pip install Pillow pyserial numpy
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

### 旧版裸串口工具

下列 uart.py 命令用于裸数据测试，与新版 CNY1 协议不兼容。按 115200 波特率、8N1、无流控传输，CRC32 只打印在本地终端。

| 方向 | 数据格式 | 每帧字节数 |
| --- | --- | ---: |
| 电脑 → 开发板 | 逐行排列，每像素 8 位灰度 | 262144 |
| 开发板 → 电脑 | 每像素 1 位，字节高位在左，1 表示白色 | 32768 |

### CNY1 实板传输

加载对应配置后可用以下命令发送原图并保存结果。将 `COM7` 换成实际的 UART 端口。已有二值结果文件时可直接执行最后一行。

```bash
python -m serial.tools.list_ports -v
python pc/canny.py --port COM7 input.bin result.bin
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
- **验收**　按[验收说明](software/BOARD.md)使用 Canny 配置和 CNY1 协议。实板归档只记录分块提交周期，未单独计量串口传输时间。

## 项目文件

| 路径 | 内容 |
| --- | --- |
| [baseline/rtl/](baseline/rtl/) | E203 内核、ICB 外设和板级顶层 |
| [baseline/firmware/](baseline/firmware/) | E04 固件和板级支持代码 |
| [baseline/sim/e04/](baseline/sim/e04/) | 测试台和 Makefile |
| [bringup/](bringup/) | 独立串口诊断逻辑、引脚约束和构建脚本 |
| [pc/](pc/) | 图像转换、串口工具、测试及基准检查 |
| [software/](software/) | RV32 固件、C 参考模型、整帧联仿和综合脚本 |

基准工程的许可条款见 [baseline/LICENSE](baseline/LICENSE)。硬件资料可查阅 [Sipeed 开发板说明](https://wiki.sipeed.com/hardware/en/tang/tang-primer-25k/primer-25k.html) 和 [官方 UART 引脚约束](https://github.com/sipeed/TangPrimer-25K-example/blob/main/UART/simple_uart/src/top.cst)。
