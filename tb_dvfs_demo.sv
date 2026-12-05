`timescale 1ns/1ps
module tb_dvfs_demo;
    logic clk = 0;
    always #5 clk = ~clk;
    logic rst = 1, accepted = 0, drained = 0;
    logic voltage_done = 0, phy_done = 0;
    logic [15:0] queued = 0;
    logic issue_enable, voltage_req, phy_req;
    logic [1:0] target_opp, active_opp;

    dvfs_demo dut (.*);

    // Drive test inputs at falling edges and inspect after the rising edge.
    task automatic step;
        @(posedge clk);
        @(negedge clk);
    endtask

    initial begin
        $dumpfile("dvfs.vcd");
        $dumpvars(0, tb_dvfs_demo);
        step();
        rst = 0;

        // Exactly seven arrivals, including one on the last edge of the window.
        // Omitting the last arrival would incorrectly select MID.
        accepted = 0;
        repeat (1) step();
        accepted = 1;
        repeat (7) step();
        accepted = 0;

        if (target_opp !== 2 || issue_enable || voltage_req || phy_req)
            $fatal(1, "HIGH should be requested, with issuing paused to drain");
        repeat (2) step();
        if (voltage_req || phy_req || active_opp !== 0)
            $fatal(1, "Transition started with a transfer outstanding");

        drained = 1;
        step();
        if (!voltage_req || phy_req) $fatal(1, "Voltage must go first");
        repeat (2) step();
        if (phy_req || issue_enable) $fatal(1, "Did not wait for voltage");
        voltage_done = 1;
        step();
        voltage_done = 0;
        if (!phy_req || issue_enable) $fatal(1, "Expected a PHY switch request");

        repeat (2) step();
        if (issue_enable || active_opp !== 0)
            $fatal(1, "Resumed before PHY readiness");
        phy_done = 1;
        step();
        phy_done = 0;
        if (active_opp !== 2 || !issue_enable) $fatal(1, "HIGH not active");
        $display("PASS: busy window, drain, voltage-first, wait for PHY");

        // Quiet arrivals but queued work requires MID.
        queued = 4;
        wait (issue_enable == 0);
        @(negedge clk);
        if (target_opp !== 1) $fatal(1, "Backlog should select MID");
        step();
        if (!phy_req || voltage_req) $fatal(1, "Clock must go first on downshift");
        phy_done = 1;
        step();
        phy_done = 0;
        if (!voltage_req || issue_enable) $fatal(1, "Expected voltage down phase");
        voltage_done = 1;
        step();
        voltage_done = 0;
        if (active_opp !== 1 || !issue_enable) $fatal(1, "MID not active");
        $display("PASS: backlog selects MID, clock-first downshift");
        $finish;
    end

    initial begin
        #2000;
        $fatal(1, "Testbench timed out");
    end
endmodule
