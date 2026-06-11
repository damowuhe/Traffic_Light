// --------------------------------------------------------------------------
// traffic_light.v - Traffic Light Controller for EP4CE6F17C8N (Cyclone IV E)
//
// Board: AWC_C4MB_V11
// Clock: 50 MHz (onboard oscillator)
//
// LED Pin Mapping (from awc_c4mb_v11.pdf schematic):
//   LED0 -> G15  (CRC_ERROR dual-purpose pin, Bank 6)
//   LED1 -> F16  (nCEO dual-purpose pin, Bank 6)
//   LED2 -> F15  (CLKUSR    dual-purpose pin, Bank 6)
//   LED3 -> D16  (Bank 6 user I/O)
//
// 7-Segment Display Pin Mapping (from awc_c4mb_v11.pdf schematic, page 3):
//   SEL5 -> B1   (Bank 1)          DIG7 -> A5   (Bank 8)
//   SEL4 -> A2   (Bank 8)          DIG6 -> B8   (Bank 8)
//   SEL3 -> B3   (Bank 8)          DIG5 -> A7   (Bank 8)
//   SEL2 -> A3   (Bank 8)          DIG4 -> B6   (Bank 8)
//   SEL1 -> B4   (Bank 8)          DIG3 -> B5   (Bank 8)
//   SEL0 -> A4   (Bank 8)          DIG2 -> A6   (Bank 8)
//   clk  -> E1                     DIG1 -> A8   (Bank 8)
//   rst_n-> E15                    DIG0 -> B7   (Bank 8)
//
// Traffic Light Sequence: Green -> Yellow -> Red -> Green -> ...
//
//   State    LED3  LED2  LED1  LED0    Meaning
//   ------   ----  ----  ----  ----    -------
//   GREEN      0     1     0     1     Green light (LED0 + LED2)
//   YELLOW     blink blink blink blink  Yellow light (all 4 LEDs flash)
//   RED        1     0     1     0     Red light (LED1 + LED3)
//
// Timing:
//   Green:  10 seconds  (countdown: 10, 9, ..., 1)
//   Yellow: 3 seconds   (countdown: 3, 2, 1)
//   Red:    20 seconds  (countdown: 20, 19, ..., 1)
//   Full cycle: 33 seconds
//
// 7-Segment Display:
//   Two rightmost digits show countdown (remaining seconds).
//   Digit-multiplexed at ~500Hz refresh.
//
// Timing Diagram:
//   t=0s             t=10s        t=13s                t=33s
//   |---- GREEN -----|-- YELLOW --|------- RED --------|-- GREEN ...
//   LED0,2 ON        all blink    LED1,3 ON             repeat
//   disp: 10,9,...,1 disp: 3,2,1  disp: 20,19,...,1     repeat
// --------------------------------------------------------------------------

module traffic_light (
    input  wire       clk,        // 50 MHz system clock
    input  wire       rst_n,      // active-low reset (KEY1 on board)
    output reg  [3:0] led,        // LED[3:0] -> LED3..LED0
    output wire [5:0] sel,        // digit select (active low, to PNP transistors)
    output wire [7:0] dig         // segment data  (active low, through 470R)
);

// --------------------------------------------------------------------------
// Timing Parameters (50 MHz clock)
//
//   10 seconds =  500,000,000 cycles  ->  29-bit counter
//   20 seconds = 1,000,000,000 cycles  ->  30-bit counter
//   3 seconds  =  150,000,000 cycles  ->  28-bit counter
//   1 second   =   50,000,000 cycles  ->  26-bit counter
//   0.5 second =   25,000,000 cycles  ->  25-bit counter
// --------------------------------------------------------------------------
parameter GREEN_SECS   = 10;                      // green duration in seconds
parameter YELLOW_SECS  = 3;                       // yellow duration in seconds
parameter RED_SECS     = 20;                      // red duration in seconds

// Main counter compare values (cycles = secs * 50,000,000 - 1)
parameter GREEN_COUNT  = 30'd499_999_999;          // 10s - 1
parameter YELLOW_COUNT = 28'd149_999_999;          // 3s  - 1
parameter RED_COUNT    = 30'd999_999_999;          // 20s - 1
parameter BLINK_COUNT  = 25'd24_999_999;           // 0.5s - 1
parameter SEC_TICK     = 26'd49_999_999;           // 1s tick - 1
parameter SCAN_COUNT   = 16'd49_999;               // display scan: 1ms per digit

// --------------------------------------------------------------------------
// State Encoding
// --------------------------------------------------------------------------
localparam GREEN  = 2'b00;
localparam YELLOW = 2'b01;
localparam RED    = 2'b10;

// --------------------------------------------------------------------------
// Registers
// --------------------------------------------------------------------------
reg [29:0] main_cnt;       // 30-bit main timer for state transitions
reg [1:0]  state;          // current state (GREEN / YELLOW / RED)
reg [24:0] blink_cnt;      // 25-bit blink sub-timer (only used in YELLOW)
reg        blink_toggle;   // blink on/off flag

reg [25:0] sec_cnt;        // 26-bit seconds tick counter (0 .. 49,999,999)
reg  [5:0] countdown;      // remaining seconds (BCD-capable, 0-63)

reg [15:0] scan_cnt;       // display scan counter
reg        dig_sel;        // 0=ones digit (sel[5]), 1=tens digit (sel[4])

reg  [3:0] tens;           // BCD tens digit of countdown
reg  [3:0] ones;           // BCD ones digit of countdown
reg  [3:0] current_digit;  // value currently being displayed (tens or ones)
reg  [7:0] seg_pattern;    // 7-segment pattern

// ==========================================================================
// Main Counter (resets on each state transition, determines state timing)
// ==========================================================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        main_cnt <= 30'd0;
    end else begin
        case (state)
            GREEN:  if (main_cnt == GREEN_COUNT)  main_cnt <= 30'd0;
                    else                           main_cnt <= main_cnt + 30'd1;
            YELLOW: if (main_cnt == {4'b0, YELLOW_COUNT}) main_cnt <= 30'd0;
                    else                           main_cnt <= main_cnt + 30'd1;
            RED:    if (main_cnt == RED_COUNT)     main_cnt <= 30'd0;
                    else                           main_cnt <= main_cnt + 30'd1;
            default: main_cnt <= 30'd0;
        endcase
    end
end

// ==========================================================================
// State Machine (Green -> Yellow -> Red -> Green -> ...)
// ==========================================================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= GREEN;
    end else begin
        case (state)
            GREEN:  if (main_cnt == GREEN_COUNT)  state <= YELLOW;
            YELLOW: if (main_cnt == {4'b0, YELLOW_COUNT}) state <= RED;
            RED:    if (main_cnt == RED_COUNT)    state <= GREEN;
            default: state <= GREEN;
        endcase
    end
end

// ==========================================================================
// Blink Timer (only active during YELLOW state)
//   0.5s ON, 0.5s OFF  ->  blink_toggle flips every 0.5s
// ==========================================================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        blink_cnt    <= 25'd0;
        blink_toggle <= 1'b0;
    end else if (state == YELLOW) begin
        if (blink_cnt == BLINK_COUNT) begin
            blink_cnt    <= 25'd0;
            blink_toggle <= ~blink_toggle;
        end else begin
            blink_cnt <= blink_cnt + 25'd1;
        end
    end else begin
        blink_cnt    <= 25'd0;
        blink_toggle <= 1'b0;
    end
end

// ==========================================================================
// LED Output Decoder
// ==========================================================================
always @(*) begin
    case (state)
        GREEN:  led = 4'b0101;    // LED0 + LED2 ON  (green light)
        YELLOW: led = blink_toggle ? 4'b1111 : 4'b0000;  // all 4 flash
        RED:    led = 4'b1010;    // LED1 + LED3 ON  (red light)
        default: led = 4'b0000;   // all off (should not occur)
    endcase
end

// ==========================================================================
// Seconds Tick Counter & Countdown
//
//   sec_cnt increments every clock cycle, wraps every 1 second.
//   countdown decrements every time sec_cnt wraps.
//   When main_cnt == 0 (start of a new state), countdown reloads with the
//   new state's duration. This avoids cross-always-block timing issues.
// ==========================================================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sec_cnt    <= 26'd0;
        countdown  <= GREEN_SECS;    // start with green countdown
    end else if (main_cnt == 30'd0) begin
        // Start of a state (counter just reset): reload countdown
        sec_cnt <= 26'd0;
        case (state)
            GREEN:  countdown <= GREEN_SECS;
            YELLOW: countdown <= YELLOW_SECS;
            RED:    countdown <= RED_SECS;
            default: countdown <= GREEN_SECS;
        endcase
    end else if (sec_cnt == SEC_TICK) begin
        // 1 second elapsed: decrement countdown
        sec_cnt <= 26'd0;
        if (countdown > 6'd0)
            countdown <= countdown - 6'd1;
    end else begin
        sec_cnt <= sec_cnt + 26'd1;
    end
end

// ==========================================================================
// BCD Conversion: split countdown into tens and ones
//   countdown range: 0 to 20 (max is RED_SECS=20), works up to 99
// ==========================================================================
always @(*) begin
    if (countdown >= 6'd10) begin
        tens = countdown / 6'd10;     // integer division
        ones = countdown % 6'd10;
    end else begin
        tens = 4'd0;
        ones = countdown[3:0];
    end
end

// ==========================================================================
// Display Scan Multiplexing (~1ms per digit → ~500Hz refresh per digit)
//
//   Two rightmost digits are used:
//     sel[5] = ones  (rightmost digit)
//     sel[4] = tens  (second from right)
//   Other digits (sel[3:0]) are always OFF (high = inactive).
// ==========================================================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        scan_cnt <= 16'd0;
        dig_sel  <= 1'b0;
    end else if (scan_cnt == SCAN_COUNT) begin
        scan_cnt <= 16'd0;
        dig_sel  <= ~dig_sel;
    end else begin
        scan_cnt <= scan_cnt + 16'd1;
    end
end

// Digit select output (active low)
assign sel = (dig_sel == 1'b0) ? 6'b011111 :   // sel[5] active (ones, rightmost)
                                 6'b101111 ;    // sel[4] active (tens, second from right)

// Current digit value for 7-segment decoding
always @(*) begin
    current_digit = (dig_sel == 1'b0) ? ones : tens;
end

// ==========================================================================
// 7-Segment Decoder (common anode → active low)
//
// Segment mapping: DIG[0]=A, DIG[1]=B, DIG[2]=C, DIG[3]=D,
//                  DIG[4]=E, DIG[5]=F, DIG[6]=G, DIG[7]=DP
//   "0" = segment ON, "1" = segment OFF (common anode, active low)
//
//        A
//      F   B
//        G
//      E   C
//        D    DP
//
// Pattern table {DP,G,F,E,D,C,B,A}:
// ==========================================================================
always @(*) begin
    case (current_digit)
        4'd0: seg_pattern = 8'b1100_0000;   // segments A,B,C,D,E,F
        4'd1: seg_pattern = 8'b1111_1001;   // segments B,C
        4'd2: seg_pattern = 8'b1010_0100;   // segments A,B,D,E,G
        4'd3: seg_pattern = 8'b1011_0000;   // segments A,B,C,D,G
        4'd4: seg_pattern = 8'b1001_1001;   // segments B,C,F,G
        4'd5: seg_pattern = 8'b1001_0010;   // segments A,C,D,F,G
        4'd6: seg_pattern = 8'b1000_0010;   // segments A,C,D,E,F,G
        4'd7: seg_pattern = 8'b1111_1000;   // segments A,B,C
        4'd8: seg_pattern = 8'b1000_0000;   // segments A,B,C,D,E,F,G
        4'd9: seg_pattern = 8'b1001_0000;   // segments A,B,C,D,F,G
        default: seg_pattern = 8'b1111_1111; // all off
    endcase
end

assign dig = seg_pattern;

endmodule
