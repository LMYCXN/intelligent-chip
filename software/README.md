# CNY1 软件接入说明

主机程序和 RV32 固件共用 main.c。主机通过标准输入输出连接 pc/canny.py，使用 reference.c 处理完整灰度图。主机内存不代表板端可用容量。RV32 版通过 UART0 通信，调用 device.h 中的外设接口。build.sh 分别生成 build/model 和 build/canny.hex。

## 数据流

串口使用 115200 8N1。多字节整数采用小端序，CRC32 与 Python zlib.crc32 一致。一次只允许一个请求。

1. 客户端发送 ASCII CNY1，等待单字节 R。
2. 每块发送一个字节的块号（0 到 31）、8192 字节逐行灰度和 4 字节 CRC32。校验覆盖块号和数据。每块收到 A 和原块号后再发下一块。
3. 序号或校验错误返回 N，外设失败返回 E。固件块内等待单字节超时约 2 秒。异常后丢弃本帧，停止发送并等待固件重新搜索帧头。
4. 最后一块确认后读取 4 字节周期数、32768 字节二值图和 4 字节 CRC32。校验覆盖周期数及图像。每字节最高位在左。客户端校验成功后才创建结果文件。

主机模型周期字段为零。固件对每次 submit 入口和出口读取 mcycle，累计 32 次差值，包含 CPU 搬运与等待，排除串口、分块校验与回读。该值不能证明整帧连续处理满足 40 ms。分块驻留和计时口径仍需课程确认。

## 硬件与设备接口

o5 基址为 0x10014000。定义 CNY_UART 时，[cny_icb.v](../baseline/rtl/ip/cny_icb.v) 替代数码管外设，[cny_pipeline.v](../baseline/rtl/ip/cny_pipeline.v) 处理连续像素。寄存器采用 32 位整字访问。默认 E04 构建仍使用原显示固件。

| 相对偏移 | 操作 | 含义 |
| --- | --- | --- |
| 0x100 | 读 | 标识 0x31594E43 |
| 0x104 | 写 | 1 重置帧，2 提交普通块，3 提交最后一块并结束整帧。提交时清除旧完成位 |
| 0x108 | 写 | 每块依次写 2048 个字，低字节对应较早像素 |
| 0x10C | 读 | 位 0 表示本次完成，位 1 表示错误。末块完成时全部输出必须可读 |
| 0x110 | 读 | 顺序读 8192 个结果字，低字节在先 |
| 0x114 | 读 | 输入像素移位、流水线排空和连通扫描的累计活动周期 |
| 0x118 | 读 | 连通扫描遍数 |

每块在 E203 的 DTCM 中占用 8192 字节。跨块保留行缓存，整帧候选与已连接边缘各占 32 KiB。最后一块完成后交替正反向扫描，直到一轮没有新增连接。读取结果时地址自动递增。硬件不保存完整 256 KiB 原图。ICB 状态轮询超时不能恢复无响应的总线。

## 复测

命令均从仓库根目录运行，生成文件位于 software/build。full.sh 和 pins.sh 使用 Verilator，支持系统路径中的 verilator_bin 或在 software/build/vtools 下解压的 Ubuntu 软件包。使用其他项目路径时设置 E04_SOURCE 或 RISCV_PREFIX。

| 命令 | 覆盖范围 | 产物 |
| --- | --- | --- |
| `bash software/full.sh noise` | CNY_SIM_IO 替换 UART0，保留真实 CPU、RAM、固件、ICB、加速器及 CRC | full.log、reply.hex、soc.edges |
| `bash software/pins.sh noise` | 双级输入同步、UART0 和 8N1 串行引脚，默认每位 16 个 SoC 周期 | pins/pins.log、pins/build/soc.edges |
| `bash software/sim.sh` | 默认固件 115200 波特率，检查 R、N 回复 | uart.vvp、canny.cst |
| `bash software/icb.sh step abrupt noise` | 错误提交、重新开始、读背压、逐字比对 | 每组同名 VCD |
| `bash software/synth.sh` | 使用原 E04 FPGA 工具链离线综合 | synth.log、canny.json |
| `bash software/route.sh` | 综合后进行离线布局布线 | route.log、timing.json |

pins.sh 默认单独编译 pins.hex，将分频寄存器改为 15。使用 `DIVISOR=216 bash software/pins.sh noise` 可按原固件设置运行，耗时较长。CNY_SIM_IO 仅用于快速仿真，综合时必须关闭。canny.cst 由 E04 约束与原诊断工程的 B3、C3 映射合成。

自选照片使用 pc/frame.py prepare 生成 software/build/photo.gray，再用 pc/canny.py --model software/build/model 生成 software/build/photo.edges。执行 `bash software/full.sh photo` 后，用 `python3 pc/reference.py software/build/photo.gray software/build/soc.edges` 独立复核。此次项目照片的 32 次 submit 合计 937621 周期，按 25 MHz 换算约 37.50 ms。该数字不包含串口、CRC 和结果读取，对其他输入的遍数没有上界保证。

pc/test_canny.py 在 Linux 下使用已编译的 model，生成 step、abrupt、noise 三组 .gray 和 .edges 文件。使用 python3 pc/reference.py software/build/noise.gray software/build/noise.edges 可复核。参考程序使用 3×3 高斯、Sobel、L1 幅值、四方向非极大值抑制和八邻域连通，低高阈值为 60 和 140，外围三圈清零。两份软件参考采用相同规则。

## 当前验证边界

完整引脚级仿真使用 noise 样例，UART 分频寄存器为 15。32 块请求均收到正确应答，固件累计 494176 周期。回传 32768 字节，CRC32 通过，与 NumPy 参考逐像素一致。115200 波特率下仅测了帧头和异常块号。

在 CNY_UART 配置中，UART0 固定连接到 B3、C3，接收端经两级触发器同步。通用 GPIO 寄存器读零、写入无效，GPIO 中断关闭。默认 E04 配置不变。最终 Yosys CHECK 为零问题，原工程部分未驱动信号及 BRAM 映射仍有警告。nextpnr 布线后的 timing.json 报告 LUT4 18667/23040、DFF 6179/23040、BSRAM 52/56。clk_soc 目标 25 MHz，估算上限 28.382 MHz。50 MHz 输入分频路径在布线后没有独立内部路径报告。板上时钟未单独测频。2026 年 12 月 23 日 COM7 实板收发通过，详见[两轮实测与复核方法](../results/2026-12-23/)。

## 复现验收包

需要前述工具及三组测试向量。noise 和 step 由 pc/test_canny.py 生成，photo 按上面的自选照片步骤准备。Windows 可用 `python -m pip install --no-compile --target software/build/host-lib pyserial==3.5` 准备串口库，将同版本源码包的 LICENSE.txt 保存为 software/build/host-lib/LICENSE-pyserial.txt。下列命令在 WSL 仓库根目录执行。sim.sh 和 synth.sh 都会重新生成固件，按顺序执行以保证打包时网表匹配。

```bash
set -e
mkdir -p software/build
bash software/sim.sh > software/build/uart-check.log
bash software/pins.sh noise > software/build/pin-check.log
bash software/synth.sh
bash software/route.sh
bash software/package.sh
```

package.sh 先检查网表时间、时钟约束和资源报告，再用 gowin_pack 的 GW5A-25A、SSPI GPIO 选项生成配置，重放引脚仿真的数据并校验压缩包。生成的 ready 目录包含固件、引脚约束、时序与回归日志、三组向量以及独立客户端。参见[板端验收步骤](BOARD.md)。
