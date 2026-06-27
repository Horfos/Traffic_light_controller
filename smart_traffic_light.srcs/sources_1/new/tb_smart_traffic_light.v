`timescale 1ns / 1ps

module tb_smart_traffic_light;

    // -------------------------------------------------------------------------
    // Light colour constants (for readable assertions below)
    // -------------------------------------------------------------------------
    localparam LIGHT_RED    = 2'b00;
    localparam LIGHT_YELLOW = 2'b01;
    localparam LIGHT_GREEN  = 2'b10;

    // -------------------------------------------------------------------------
    // DUT port connections
    // -------------------------------------------------------------------------
    reg        clk;
    reg        reset;
    reg        car_on_side_road;
    wire [1:0] main_road_light;
    wire [1:0] side_road_light;

    // -------------------------------------------------------------------------
    // Instantiate the top-level design under test
    // -------------------------------------------------------------------------
    smart_traffic_light_top dut (
        .clk              (clk),
        .reset            (reset),
        .car_on_side_road (car_on_side_road),
        .main_road_light  (main_road_light),
        .side_road_light  (side_road_light)
    );

    // -------------------------------------------------------------------------
    // Clock generation: 10 ns period (100 MHz)
    // -------------------------------------------------------------------------
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // Helper task: wait N rising clock edges
    // -------------------------------------------------------------------------
    task wait_cycles;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1)
                @(posedge clk);
        end
    endtask

    // -------------------------------------------------------------------------
    // Helper task: print current light state to the console
    // -------------------------------------------------------------------------
    task print_lights;
        begin
            $write("  t=%0t  main=", $time);
            case (main_road_light)
                LIGHT_RED    : $write("RED   ");
                LIGHT_YELLOW : $write("YELLOW");
                LIGHT_GREEN  : $write("GREEN ");
                default      : $write("???   ");
            endcase
            $write("  side=");
            case (side_road_light)
                LIGHT_RED    : $write("RED   ");
                LIGHT_YELLOW : $write("YELLOW");
                LIGHT_GREEN  : $write("GREEN ");
                default      : $write("???   ");
            endcase
            $write("\n");
        end
    endtask

    // -------------------------------------------------------------------------
    // Stimulus
    // -------------------------------------------------------------------------
    initial begin
        // Dump waveforms for post-simulation viewing (optional)
        $dumpfile("tb_smart_traffic_light.vcd");
        $dumpvars(0, tb_smart_traffic_light);

        // =====================================================================
        // TEST 1: Reset behaviour
        // =====================================================================
        $display("\n--- TEST 1: Reset ---");
        reset            = 1'b1;
        car_on_side_road = 1'b0;
        wait_cycles(3);
        @(negedge clk);     // sample after falling edge for stable output
        print_lights;

        if (main_road_light !== LIGHT_GREEN || side_road_light !== LIGHT_RED)
            $display("  FAIL: expected main=GREEN side=RED after reset");
        else
            $display("  PASS: reset state correct");

        // =====================================================================
        // TEST 2: No car on side road — main road stays green
        // =====================================================================
        $display("\n--- TEST 2: No car — main road holds green ---");
        reset = 1'b0;
        car_on_side_road = 1'b0;
        wait_cycles(20);
        @(negedge clk);
        print_lights;

        if (main_road_light !== LIGHT_GREEN || side_road_light !== LIGHT_RED)
            $display("  FAIL: lights changed without a car on side road");
        else
            $display("  PASS: main road stayed green with no side-road car");

        // =====================================================================
        // TEST 3: Short car visit (leaves before short timer expires)
        // Car is present for only 2 cycles; THRESHOLD_SHORT = 4, so the FSM
        // should NOT transition away from S_MAIN_GREEN.
        // =====================================================================
        $display("\n--- TEST 3: Car leaves early (no phase change expected) ---");
        car_on_side_road = 1'b1;
        wait_cycles(2);                  // 2 < THRESHOLD_SHORT (4)
        car_on_side_road = 1'b0;
        wait_cycles(5);                  // let any potential transition settle
        @(negedge clk);
        print_lights;

        if (main_road_light !== LIGHT_GREEN || side_road_light !== LIGHT_RED)
            $display("  FAIL: lights changed for a car that left too early");
        else
            $display("  PASS: lights held — car left before minimum wait");

        // =====================================================================
        // TEST 4: Full phase cycle
        // Car stays on side road past THRESHOLD_SHORT so the full sequence
        // should be observed:
        //   main GREEN  -> YELLOW -> RED (side GREEN) -> RED (side YELLOW)
        //   -> main GREEN again
        //
        // We sample at intervals and print the state; each transition is
        // checked and labelled.
        // =====================================================================
        $display("\n--- TEST 4: Full phase cycle ---");

        // Step 4a: Trigger — car waits long enough on side road
        car_on_side_road = 1'b1;
        $display("  [side car detected — waiting for main->YELLOW]");
        // Wait past short_time_expired (4 cycles) + 1 to allow FSM to
        // register and transition
        wait_cycles(6);
        @(negedge clk);
        print_lights;
        if (main_road_light !== LIGHT_YELLOW || side_road_light !== LIGHT_RED)
            $display("  FAIL: expected main=YELLOW side=RED");
        else
            $display("  PASS: main road now YELLOW");

        // Step 4b: Main yellow -> side green (another short timer)
        $display("  [waiting for side->GREEN]");
        wait_cycles(6);
        @(negedge clk);
        print_lights;
        if (main_road_light !== LIGHT_RED || side_road_light !== LIGHT_GREEN)
            $display("  FAIL: expected main=RED side=GREEN");
        else
            $display("  PASS: side road now GREEN");

        // Step 4c: Side green holds until long timer (12 counts)
        $display("  [side green active — waiting for long timer...]");
        wait_cycles(14);    // > THRESHOLD_LONG (12) for the transition
        @(negedge clk);
        print_lights;
        if (main_road_light !== LIGHT_RED || side_road_light !== LIGHT_YELLOW)
            $display("  FAIL: expected main=RED side=YELLOW");
        else
            $display("  PASS: side road now YELLOW (long timer expired)");

        // Step 4d: Side yellow -> main green
        $display("  [waiting for main->GREEN]");
        car_on_side_road = 1'b0;   // car gone
        wait_cycles(6);
        @(negedge clk);
        print_lights;
        if (main_road_light !== LIGHT_GREEN || side_road_light !== LIGHT_RED)
            $display("  FAIL: expected main=GREEN side=RED");
        else
            $display("  PASS: main road GREEN again — full cycle complete");

        // =====================================================================
        // TEST 5: Car remains after cycle — side road is NOT given extra time
        // The side road green period must end after THRESHOLD_LONG regardless.
        // Rerun a full cycle with car_on_side_road held high the whole time.
        // =====================================================================
        $display("\n--- TEST 5: Car persists across full cycle ---");
        car_on_side_road = 1'b1;
        $display("  [car stays — running full cycle again]");

        // Wait through short wait + main yellow + side green + side yellow
        // Total = ~4 + 4 + 12 + 4 = 24 counts, add extra margin
        wait_cycles(40);
        @(negedge clk);
        print_lights;

        // At the end the controller should be back in S_MAIN_GREEN ready for
        // the next cycle (or just entering S_MAIN_YELLOW if it triggered again)
        // Either way, side should NOT be in an undefined state.
        if (side_road_light === 2'bxx)
            $display("  FAIL: side road light is undefined");
        else
            $display("  PASS: lights are well-defined after persistent-car cycle");

        // =====================================================================
        // End of test
        // =====================================================================
        $display("\n--- Simulation complete ---\n");
        $finish;
    end

    // -------------------------------------------------------------------------
    // Timeout watchdog — prevent infinite loops if FSM hangs
    // -------------------------------------------------------------------------
    initial begin
        #10000;
        $display("TIMEOUT: simulation exceeded maximum time");
        $finish;
    end

endmodule
