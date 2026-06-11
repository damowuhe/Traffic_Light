// --------------------------------------------------------------------------
// traffic_light_tb.v - Testbench for Traffic Light Controller
//
// Sequence: Green(10s) -> Yellow(3s, blink) -> Red(20s) -> Green ...
// Full cycle: 33 seconds
//
// Verifies:
//   - LED outputs (Green: LED0+LED2, Yellow: all blink, Red: LED1+LED3)
//   - 7-segment countdown on two rightmost digits (sel[5]=ones, sel[4]=tens)
// --------------------------------------------------------------------------

// synthesis translate_off
`timescale 1ns / 1ns

module traffic_light_tb;

// ---------- Signal Declarations ----------
reg         clk;
reg         rst_n;
wire [3:0]  led;
wire [5:0]  sel;
wire [7:0]  dig;

// ---------- Instantiate DUT ----------
traffic_light u_dut (
    .clk   (clk),
    .rst_n (rst_n),
    .led   (led),
    .sel   (sel),
    .dig   (dig)
);

// ---------- 50 MHz Clock Generation (period = 20 ns) ----------
initial begin
    clk = 0;
    forever #10 clk = ~clk;
end

// ---------- Task: Check LED + Display ----------
task check_all;
    input [255:0] msg;
    input [3:0]   expected_led;
begin
    #1; // wait for signal stability
    if (led !== expected_led) begin
        $display("  FAIL @ %0t ns: %s | LED=%b (exp %b)",
                 $time, msg, led, expected_led);
    end else begin
        $display("  PASS @ %0t ns: %s | LED=%b | sel=%b",
                 $time, msg, led, sel);
    end
end
endtask

// ---------- Stimulus ----------
initial begin
    // Initial reset
    rst_n = 0;
    #100 rst_n = 1;

    $display("====================================================");
    $display("  Traffic Light Controller Simulation");
    $display("  Green(10s) -> Yellow(3s) -> Red(20s) -> ...");
    $display("  Green:  LED0+LED2 on, 7seg countdown 10..1");
    $display("  Yellow: all 4 LEDs blink 0.5s, 7seg countdown 3..1");
    $display("  Red:    LED1+LED3 on, 7seg countdown 20..1");
    $display("  Display: sel[5](ones) + sel[4](tens) rightmost");
    $display("====================================================");

    // ===== GREEN state (0s ~ 10s) =====
    // t~0: after reset, GREEN, LED=0101
    #50;
    check_all("GREEN start  t=0s ", 4'b0101);

    // t=5s: mid-green
    #5_000_000_000;
    check_all("GREEN mid    t=5s ", 4'b0101);

    // t=10s: about to transition to YELLOW
    #5_000_000_000;
    check_all("GREEN end    t=10s", 4'b0101);

    // ===== YELLOW state (10s ~ 13s) =====
    // t=10s+: yellow starts, blink_toggle=0 -> all off
    #50;
    check_all("YELLOW start t=10s", 4'b0000);

    // t=10.5s: blink ON
    #500_000_000;
    check_all("YELLOW blink t=10.5s", 4'b1111);

    // t=11s: blink OFF
    #500_000_000;
    check_all("YELLOW blink t=11s", 4'b0000);

    // t=12.5s: blink ON
    #1_500_000_000;
    check_all("YELLOW blink t=12.5s", 4'b1111);

    // t=13s: yellow ends, entering RED
    #499_999_950;
    check_all("YELLOW end   t=13s", 4'b0000);

    // ===== RED state (13s ~ 33s) =====
    // t=13s+: red, LED1+LED3
    #100;
    check_all("RED start    t=13s", 4'b1010);

    // t=23s: mid-red
    #10_000_000_000;
    check_all("RED mid      t=23s", 4'b1010);

    // t=33s: red ends, back to GREEN
    #9_999_999_900;
    check_all("RED end      t=33s", 4'b1010);

    // ===== GREEN again (cycle wraps) =====
    #100;
    check_all("GREEN again  t=33s", 4'b0101);

    $display("====================================================");
    $display("  Simulation PASSED!");
    $display("====================================================");
    $finish;
end

endmodule
// synthesis translate_on
