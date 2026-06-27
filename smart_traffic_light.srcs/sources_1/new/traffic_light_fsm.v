`timescale 1ns / 1ps

module traffic_light_fsm (
    input  wire        clk,
    input  wire        reset,
    input  wire        car_on_side_road,
    input  wire        short_time_expired,
    input  wire        long_time_expired,
    output reg  [1:0]  main_road_light,
    output reg  [1:0]  side_road_light,
    output reg         timer_start,
    output reg         timer_reset
);

    // Light colour constants
    localparam LIGHT_RED    = 2'b00;
    localparam LIGHT_YELLOW = 2'b01;
    localparam LIGHT_GREEN  = 2'b10;

    // State encoding (2-bit, binary)
    
    localparam [1:0]
        S_MAIN_GREEN  = 2'b00,  // default: main road has right of way
        S_MAIN_YELLOW = 2'b01,  // main road yielding to side road
        S_SIDE_GREEN  = 2'b10,  // side road has right of way
        S_SIDE_YELLOW = 2'b11;  // side road yielding back to main road

    // Current and next state registers
    reg [1:0] current_state;
    reg [1:0] next_state;

    // State register — synchronous reset to default (main road green)

    always @(posedge clk) begin
        if (reset)
            current_state <= S_MAIN_GREEN;
        else
            current_state <= next_state;
    end


    // Next state and output logic (Mealy: depends on state + inputs)

    always @(*) begin
        // Safe defaults: keep current state, timer idle, lights unchanged
        next_state      = current_state;
        timer_start     = 1'b0;
        timer_reset     = 1'b0;
        main_road_light = LIGHT_GREEN;  // will be overridden per state
        side_road_light = LIGHT_RED;

        case (current_state)


            // S_MAIN_GREEN
            // Main road is green; side road is red
            // Run the timer only while a car is waiting on the side road
            // Transition to S_MAIN_YELLOW once the car has waited long enough(short_time_expired), signalling that the side road deserves service

            S_MAIN_GREEN: begin
                main_road_light = LIGHT_GREEN;
                side_road_light = LIGHT_RED;

                if (car_on_side_road) begin
                    // Count how long the car has been waiting
                    timer_start = 1'b1;

                    if (short_time_expired) begin
                        // Car waited minimum time, begin yielding main road
                        timer_reset = 1'b1;     // reset for next phase timing
                        next_state  = S_MAIN_YELLOW;
                    end
                end
                else begin
                    // No car on side road; reset timer so we start fresh whenever a car does appear
                    timer_reset = 1'b1;
                end
            end

            // S_MAIN_YELLOW
            // Main road transitions from green to red
            // Use the short timer to hold the yellow phase
            // Side road remains red during this transition

            S_MAIN_YELLOW: begin
                main_road_light = LIGHT_YELLOW;
                side_road_light = LIGHT_RED;

                timer_start = 1'b1;

                if (short_time_expired) begin
                    // Yellow phase complete; give side road the green
                    timer_reset = 1'b1;
                    next_state  = S_SIDE_GREEN;
                end
            end

            // S_SIDE_GREEN
            // Side road is green; main road is red
            // Regardless of continued car presence on the side road, we only grant green for the long-timer period (max side road green time)

            S_SIDE_GREEN: begin
                main_road_light = LIGHT_RED;
                side_road_light = LIGHT_GREEN;

                timer_start = 1'b1;

                if (long_time_expired) begin
                    // Side road's maximum green time is up
                    timer_reset = 1'b1;
                    next_state  = S_SIDE_YELLOW;
                end
            end

            // S_SIDE_YELLOW
            // Side road transitions from green to red
            // Use the short timer to hold the yellow phase
            // Main road remains red during this transition

            S_SIDE_YELLOW: begin
                main_road_light = LIGHT_RED;
                side_road_light = LIGHT_YELLOW;

                timer_start = 1'b1;

                if (short_time_expired) begin
                    // Yellow phase complete; return right of way to main road
                    timer_reset = 1'b1;
                    next_state  = S_MAIN_GREEN;
                end
            end

            // Default: recover to safe state (main road green) on any unexpected state encoding

            default: begin
                main_road_light = LIGHT_GREEN;
                side_road_light = LIGHT_RED;
                timer_reset     = 1'b1;
                next_state      = S_MAIN_GREEN;
            end

        endcase
    end

endmodule
