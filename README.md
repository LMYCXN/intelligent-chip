# Tang Primer 25K · E203 项目记录

## 2026-12-15　Flash 与电脑端离线检查

用户要求继续。Codex 检查 E04 源码和既有联仿产物，生成 pc 下的辅助工具。未改动基准 RTL，未连接实板或擦写 Flash。

运行 `python pc/check_baseline.py` 检查 cosim.vvp 和 timing.json。首次解析漏掉 Icarus 的 module 后逗号，修正后对照原始实例行，确认显示外设 1 个、UART 收发模块存在、sirv_flash_qspi_top 和 sirv_flash_qspi 均为 0。此结果仅反映联仿层级。

- baseline/rtl/core/e203_subsys_perips.v 的 o5 在 0x10014000 接数码管，2623 行附近的 QSPI0 实例被注释。固件头文件的 SPI0_CTRL_ADDR 不适用于此构建。不要直接用这个地址访问 Flash。
- e203_soc_demo.v 未传出四路数据输出使能，e04_tang_primer_25k.v 第 35 至 38 行将输入绑高、输出悬空。恢复控制器还需处理地址解码和双向引脚。
- [LiteX 板定义](https://github.com/litex-hub/litex-boards/blob/master/litex_boards/platforms/sipeed_tang_primer_25k.py#L19-L32)给出候选 CS、CLK 和 DQ0～3 分别为 E6、E7、D6、E5、D5、E4。实板版本、引脚复用、芯片型号与四线模式仍需确认。
- 若计时包含一次原图读取，最低有效带宽为 6.5536 MB/s。按单倍数据率连续读，单线 25 MHz、四线 12.5 MHz 和四线 25 MHz 分别至少需要 83.886、41.943 和 20.972 ms。未计指令、等待、输出或计算。这些是假设值，不是板测成绩。
- 建议下次先核对原理图并进行只读 JEDEC ID 检查，再测连续读带宽。尚未划定配置与数据分区，不做擦写。小组需独立确定存储架构并实测完整处理时间。

### 电脑端工具

Python 和 Pillow 13.0.0 已验证。以下命令从项目根目录执行，输出文件必须尚不存在。

    python pc/frame.py prepare input.png input.bin
    python pc/frame.py gray input.bin preview.png
    python pc/frame.py edges result.bin result.png
    python -m unittest discover -s pc -v

prepare 按 EXIF 转正后等比例缩放并居中裁剪，按行输出 512×512 灰度字节。edges 暂定每字节最高位对应最左像素，1 为白色，输入 32768 字节。CRC32 仅打印，不放入有效载荷。灰度往返、彩色缩放、位序与跨行边界、长度异常四项离线测试通过。尚未验证实际 UART 传输。

## 2026-12-15　实物照片核对

用户提供 [包装照片](25k%20pic/1797329302624.jpg) 和 [开发板与配件照片](25k%20pic/1797329331387.jpg)。Codex 根据照片核对，右侧为 Tang Primer 25K 核心板和 Dock，左侧为四位 LED 数码管模块。Dock 上沿的 40 针排针空置，照片中没有独立 SDRAM 模块。尚未通电验证。

后续按无外接 SDRAM 准备。先用板载 USB-C 调试接口验证串口收发。完整原图无法放入剩余 BSRAM，分块方案需确认课程是否允许分批存入 SoC、如何计时，以及如何验证跨块边缘连接。暂不采购配件。

## 2026-12-15　复建 E04

本次复现的是按键计数和数码管显示实验。Canny 加速器、图像串口传输、40 ms 计时及实板验证尚未完成。

在 Ubuntu-22.04 中进入本目录执行 `bash run_e04.sh`。首次运行从 D:/develop/智能芯片/e203/e203_peripheral_example 复制基础源码，后续使用 baseline 副本。可通过 E04_SOURCE 指定原工程绝对路径。交叉编译器和 FPGA 工具仍从原工程读取。脚本会覆盖本目录中的同名构建结果与日志。重跑前请先归档需要保留的文件。

| 检查 | 本次结果 |
|---|---|
| ICB 仿真 | PASS，覆盖寄存器读回、字节掩码、背压、错误响应、复位和扫描 |
| SoC 联仿 | PASS，验证加减、回绕、复位。仿真缩短了消抖和扫描周期 |
| 实板参数固件 | RV32IMA，text 528 B，bss 2048 B |
| router2 布局布线 | clk_soc 约束 25 MHz，估算上限 27.76 MHz |
| 资源 | LUT4 15804/23040，DFF 4319/23040，BSRAM 16/56 |

命令及输出见 [测试日志](logs/test.log) 和 [构建日志](logs/fpga.log)。波形、配置文件和报告位于 baseline/sim/e04/build。进入该目录后执行 `sha256sum -c ../../../../logs/sha256.txt` 核验同批产物。

### 排错与待验证项

- WSL 实际发行版为 Ubuntu-22.04。首次复制后 Make 提示约 0.09 秒的时钟偏差。本轮在新目录用 -B 强制构建。
- Yosys 报告 AON 等信号无驱动。需逐项确认裁剪路径是否可达。nextpnr 提示 gpio_in[0] 未走专用布线。时序估算不能替代实板测试。
- 先核对 Dock、数码管模块及 SEG_C 的 H8 映射。首次仅加载 e04_tang_primer_25k.fs 到 SRAM，观察上电 0000、KEY2 回绕 9999、KEY1 回绕 0000、长按单次触发和 KEY4 复位。记录板卡版本、配置哈希和实测现象。
- [厂商规格](https://wiki.sipeed.com/hardware/en/tang/tang-primer-25k/primer-25k.html)列出 56 块共 1008 Kibit BSRAM，当前剩余 40 块，理论上限 90 KiB。单帧输入需 256 KiB，按位打包的输出另需 32 KiB。优先核实是否有 40 针 SDRAM 模块。若无，分块处理前需确认课程对整帧驻留和计时范围的要求。
- E04 顶层没有导出 UART 收发引脚。后续需核对 Dock 串口映射并单独进行回环测试。

### AI 使用记录

用户提供交接目录，确认 25K、尚未上板，并指示“好的，你继续”。前期使用 PDF 技能读取任务书。本次由 Codex 核对交接文档、编写 run_e04.sh、执行原 E04 测试及构建、整理结果。复用原实验 RTL、固件及测试台。脚本由两项 PASS、构建退出码和产物清单初验，小组实板验收待补。
