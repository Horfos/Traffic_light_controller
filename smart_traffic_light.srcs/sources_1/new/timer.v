`timescale 1ns / 1ps

module timer (
    input  wire clk,
    input  wire reset,
    input  wire timer_start,
    input  wire timer_reset,
    output reg  short_time_expired,
    output reg  long_time_expired
);

    // Timing thresholds (counts, i.e. number of clock edges to wait)
    // Adjust these parameters to tune signal durations at a higher level
    // For real hardware running at 50 MHz these would be much larger; here they are kept small for simulation clarity

    // These parameters can be changed according to requirement, hence flexible system
    parameter THRESHOLD_SHORT = 4'd4;   // short delay: car must wait this longmon side road before getting green
    parameter THRESHOLD_LONG  = 4'd12;  // long delay: max green time on side road before returning to main road

    // 4-bit counter, supports counts(MOD-16)
    reg [3:0] count;

    // -------------------------------------------------------------------------
    // Counter logic
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (reset || timer_reset) begin
            // Synchronous reset: clear counter and both expired flags
            count              <= 4'd0;
            short_time_expired <= 1'b0;
            long_time_expired  <= 1'b0;
        end
        else if (timer_start) begin
            count <= count + 4'd1;

            // Assert short_time_expired the cycle the threshold is reached, keep it asserted until a reset clears it
            if (count >= THRESHOLD_SHORT)
                short_time_expired <= 1'b1;
            else
                short_time_expired <= 1'b0;

            // Assert long_time_expired once the longer threshold is reached
            if (count >= THRESHOLD_LONG)
                long_time_expired <= 1'b1;
            else
                long_time_expired <= 1'b0;
        end
        // If timer_start is de-asserted and no reset, hold the current count and expired signals (the FSM may need to read them after stopping)
    end

endmodule
