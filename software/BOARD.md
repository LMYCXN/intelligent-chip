# Tang Primer 25K 离线验收包

适用于 GW5A-LV25MG121NC1/I0，50 MHz 输入 E2，SoC 二分频，UART0 接收 B3、发送 C3。Canny 固定使用 UART0，数码管关闭。按键 KEY4（A10，低有效）复位。测试图为 512×512 灰度图，结果为高位在左的二值图。

## 现在可以做的离线检查

解压后在本目录打开终端，使用 Python 3.10 或更新版本运行。不指定端口时只检查 SHA256SUMS 和串口库，不访问实板。压缩包内带 pyserial 3.5 及其许可文件。

    python acceptance.py

## 获准上板后

1. 核对板卡、引脚和下载器，关闭串口终端。将 Dock 调试接口接入电脑。下列命令供以后手动运行，使用 openFPGALoader 的 SRAM 模式，断电即失效。不要将文件写入 Flash。使用 WSL 时需先让目标 USB 设备对 WSL 可见。
2. 在能访问下载器的环境中，从解压目录加载。

       openFPGALoader -b tangprimer25k -m canny_25k.fs

3. 下载完成后释放下载器。如果把 USB 转给了 WSL，先解除转接，再在 Windows 设备管理器确认串口 B 的实际端口号。历史端口为 COM7。保持供电，等待至少一秒。未连接外接数码管模块时无需按 KEY4，需要复位可重新加载 SRAM。
4. 在 Windows 解压目录运行下面的命令，将 COM7 换成实际端口。请勿在上板前执行带端口的命令。

       python acceptance.py --port COM7 --case noise
       python acceptance.py --port COM7 --case all

115200、8N1、无流控。每帧串口传输约 26 秒，三帧约 80 秒。程序要求完整应答、CRC32 正确、像素零差异和累计 submit 时间不超过 40 ms。计时只含 32 块的 CPU 提交和外设等待，排除接收、校验和结果回传。每次运行在 runs 子目录保存二值数据、PBM 预览和 JSON 记录。

超时先检查端口 B、串口占用、USB 转接状态及 KEY4。若返回 N 或 E，复位后重试并保留错误信息。不要用裸回环程序向该配置发送测试流。电路以 16 行为一块连续处理，未保存整幅原始灰度图。仿真和离线时序均需以后配合实板复核。
