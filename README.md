# Traffic Light Controller (交通灯控制器)

基于 FPGA 的交通灯控制器，使用 Verilog 实现，运行于 Cyclone IV E 开发板。

## 硬件平台

| 项目 | 规格 |
|------|------|
| **开发板** | AWC_C4MB_V11 |
| **FPGA 芯片** | EP4CE6F17C8N (Cyclone IV E) |
| **时钟** | 50 MHz 板载晶振 |
| **开发工具** | Quartus Prime 18.0 Standard Edition |
| **仿真工具** | ModelSim (Verilog) |

## 功能说明

交通灯按照 **绿 → 黄 → 红 → 绿** 的顺序循环切换：

| 状态 | 持续时间 | LED 显示 | 数码管显示 |
|------|----------|----------|-------------|
| 🟢 绿灯 (GREEN) | 10 秒 | LED0 + LED2 亮 | 倒计时 10 → 1 |
| 🟡 黄灯 (YELLOW) | 3 秒 | 全部 4 个 LED 闪烁 (0.5s 周期) | 倒计时 3 → 1 |
| 🔴 红灯 (RED) | 20 秒 | LED1 + LED3 亮 | 倒计时 20 → 1 |

- **完整周期**: 33 秒
- **数码管**: 最右侧两位显示剩余秒数（十位 + 个位），刷新率约 500Hz

## 引脚分配

### LED 输出

| 信号 | FPGA 引脚 | 说明 |
|------|-----------|------|
| led[0] | G15 | LED0 (绿灯) |
| led[1] | F16 | LED1 (红灯) |
| led[2] | F15 | LED2 (绿灯) |
| led[3] | D16 | LED3 (红灯) |

### 数码管

| 信号 | FPGA 引脚 | 说明 |
|------|-----------|------|
| sel[5:0] | B1, A2, B3, A3, B4, A4 | 位选 (低有效) |
| dig[7:0] | A5, B8, A7, B6, B5, A6, A8, B7 | 段选 (低有效) |

### 控制信号

| 信号 | FPGA 引脚 | 说明 |
|------|-----------|------|
| clk | E1 | 50 MHz 时钟输入 |
| rst_n | E15 | 复位 (KEY1, 低有效) |

## 模块接口

```
module traffic_light (
    input  wire       clk,      // 50 MHz 系统时钟
    input  wire       rst_n,    // 低有效复位
    output reg  [3:0] led,      // LED[3:0] 输出
    output wire [5:0] sel,      // 数码管位选 (低有效)
    output wire [7:0] dig       // 数码管段选 (低有效，共阳极)
);
```

## 项目文件

| 文件 | 说明 |
|------|------|
| `traffic_light.v` | 主设计文件 (RTL) |
| `traffic_light_tb.v` | 仿真测试文件 |
| `traffic_light.qpf` | Quartus 项目文件 |
| `traffic_light.qsf` | 引脚与设置文件 |

## 仿真

使用 ModelSim 运行 `traffic_light_tb.v`，仿真时长约 40 秒（一个完整周期），验证项包括：

- 各状态 LED 输出正确性
- 黄灯 0.5s 闪烁周期
- 数码管倒计时显示

## 使用方法

1. 用 Quartus Prime 18.0 打开 `traffic_light.qpf`
2. 编译项目 (Processing → Start Compilation)
3. 通过 USB Blaster 下载到开发板 (Tools → Programmer)

## License

MIT License
