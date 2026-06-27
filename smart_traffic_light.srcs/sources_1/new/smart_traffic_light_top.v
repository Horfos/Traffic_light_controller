`timescale 1ns / 1ps

module smart_traffic_light_top (
    input  wire        clk,               // system clock
    input  wire        reset,             // active-high synchronous reset
    input  wire        car_on_side_road,  // 1 while sensor detects a vehicle
    output wire [1:0]  main_road_light,   // main road traffic light colour
    output wire [1:0]  side_road_light    // side road traffic light colour
);

    // Internal wires connecting FSM outputs to timer inputs and vice versa

    // FSM -> Timer control signals
    wire timer_start;           // FSM instructs timer to count
    wire timer_reset;           // FSM instructs timer to clear

    // Timer -> FSM status signals
    wire short_time_expired;    // timer tells FSM short threshold was reached
    wire long_time_expired;     // timer tells FSM long  threshold was reached

    // Instantiate the Mealy FSM controller

    traffic_light_fsm fsm_inst (
        .clk                 (clk),
        .reset               (reset),
        .car_on_side_road    (car_on_side_road),
        .short_time_expired  (short_time_expired),
        .long_time_expired   (long_time_expired),
        .main_road_light     (main_road_light),
        .side_road_light     (side_road_light),
        .timer_start         (timer_start),
        .timer_reset         (timer_reset)
    );

    // Instantiate the configurable MOD-16 timer
    // Timing parameters can be overridden here for FPGA-specific clock rates

    timer #(
        .THRESHOLD_SHORT (4'd4),    // 4 counts  = yellow phase / min side wait
        .THRESHOLD_LONG  (4'd12)    // 12 counts = maximum side road green time
    ) timer_inst (
        .clk                 (clk),
        .reset               (reset),
        .timer_start         (timer_start),
        .timer_reset         (timer_reset),
        .short_time_expired  (short_time_expired),
        .long_time_expired   (long_time_expired)
    );

endmodule
