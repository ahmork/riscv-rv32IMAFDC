`timescale 1ns/1ps
// =============================================================================
// tb_riscv_core -- the single self-checking testbench for riscv_core.
//
// It runs every test program listed in tests/core/suites.txt, one after another, covering
// RV32I, M, A, F, D, C, Zicsr and the pipeline hazard cases (forwarding, load-use stalls,
// multi-cycle MUL/DIV/FDIV/FSQRT, branch flushes). The core has 4 KB instruction ROM and
// 4 KB data RAM, so the instructions are split over several short programs.
//
// For each program the testbench
//   1. loads the instruction ROM and data RAM images (golden/<suite>/text.hex, data.hex),
//   2. resets the core and runs until the program writes the "tohost" word,
//   3. compares the whole data RAM, all 31 integer registers and all 32 FP registers with the
//      golden results, which were produced by running the same program on Spike.
// Mismatches are reported by result block (e.g. rv32i/branch) so the failing instruction group
// is obvious. Run from the repository root:  vvp build/tb_riscv_core.vvp  [+DIR=tests/core]
// =============================================================================
module tb_riscv_core;

    localparam TOHOST_WORD = 10'h3C0;       // 0x8000_1F00 in the 4 KB data RAM
    localparam CHECK_WORDS = 960;           // everything below the tohost mailbox

    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    riscv_core #(.RESET_PC(32'h8000_0000)) dut (.clk(clk), .rst_n(rst_n));

    // ---- golden data for the current suite ----
    reg [31:0] exp_ram [0:1023];
    reg [31:0] exp_x   [0:31];
    reg [63:0] exp_f   [0:31];

    reg [8*24-1:0] group_name  [0:63];      // last entry (index ngroups) collects words outside every block
    integer        group_start [0:63];
    integer        group_len   [0:63];
    integer        group_bad   [0:63];
    integer        ngroups;

    reg [8*256-1:0] dir, suite, path;
    integer manifest, gfile, scan;
    integer maxcyc, cyc, done_cnt, nsuites, nfail_suites;
    integer total_checks, total_errors, suite_errors, shown;
    integer i, g;
    reg [8*24-1:0] gname_tmp;
    integer gs, gl;

    task load_suite;
        begin
            $sformat(path, "%0s/golden/%0s/text.hex", dir, suite);   $readmemh(path, dut.u_instr_mem.mem);
            $sformat(path, "%0s/golden/%0s/data.hex", dir, suite);   $readmemh(path, dut.u_data_mem.mem);
            $sformat(path, "%0s/golden/%0s/ram.hex",  dir, suite);   $readmemh(path, exp_ram);
            $sformat(path, "%0s/golden/%0s/xregs.hex", dir, suite);  $readmemh(path, exp_x);
            $sformat(path, "%0s/golden/%0s/fregs.hex", dir, suite);  $readmemh(path, exp_f);
            ngroups = 0;
            $sformat(path, "%0s/golden/%0s/groups.txt", dir, suite);
            gfile = $fopen(path, "r");
            if (gfile == 0) begin
                $display("ERROR: cannot open %0s", path);
                $finish;
            end
            while ($fscanf(gfile, "%s %d %d", gname_tmp, gs, gl) == 3) begin
                group_name[ngroups]  = gname_tmp;
                group_start[ngroups] = gs;
                group_len[ngroups]   = gl;
                ngroups = ngroups + 1;
            end
            $fclose(gfile);
            group_name[ngroups]  = "data";
            group_start[ngroups] = 0;
            group_len[ngroups]   = 0;
            for (i = 0; i <= ngroups; i = i + 1) group_bad[i] = 0;
        end
    endtask

    // Run until the program stores to tohost, then let the pipeline drain.
    task run_program;
        begin
            rst_n = 1'b0;
            repeat (3) @(posedge clk);
            rst_n = 1'b1;
            cyc = 0;
            done_cnt = -1;
            while (done_cnt < 20 && cyc < maxcyc) begin
                @(posedge clk);
                cyc = cyc + 1;
                if (done_cnt < 0 && dut.DMemWriteM && dut.ALUResultM[11:2] == TOHOST_WORD && dut.DMemWriteDataM != 32'b0)
                    done_cnt = 0;
                if (done_cnt >= 0) done_cnt = done_cnt + 1;
            end
        end
    endtask

    function integer find_group(input integer word);
        integer k;
        begin
            find_group = ngroups;
            for (k = 0; k < ngroups; k = k + 1)
                if (word >= group_start[k] && word < group_start[k] + group_len[k]) find_group = k;
        end
    endfunction

    task check_suite;
        reg [31:0] got32;
        reg [63:0] got64;
        begin
            suite_errors = 0;
            shown = 0;
            if (done_cnt < 0) begin
                $display("  FAIL  %0s: program did not finish within %0d cycles", suite, maxcyc);
                suite_errors = suite_errors + 1;
            end
            for (i = 0; i < CHECK_WORDS; i = i + 1) begin
                got32 = dut.u_data_mem.mem[i];
                total_checks = total_checks + 1;
                if (got32 !== exp_ram[i]) begin
                    g = find_group(i);
                    group_bad[g] = group_bad[g] + 1;
                    suite_errors = suite_errors + 1;
                    if (shown < 8) begin
                        $display("  FAIL  %0s/%0s: RAM word %0d (0x%08h): expected 0x%08h, got 0x%08h",
                                 suite, group_name[g], i, 32'h8000_1000 + 4*i, exp_ram[i], got32);
                        shown = shown + 1;
                    end
                end
            end
            for (i = 1; i < 32; i = i + 1) begin
                total_checks = total_checks + 1;
                if (dut.u_reg_file.regs[i] !== exp_x[i]) begin
                    suite_errors = suite_errors + 1;
                    $display("  FAIL  %0s: x%0d expected 0x%08h, got 0x%08h", suite, i, exp_x[i], dut.u_reg_file.regs[i]);
                end
            end
            for (i = 0; i < 32; i = i + 1) begin
                got64 = dut.u_fp_reg_file.regs[i];
                total_checks = total_checks + 1;
                if (got64 !== exp_f[i]) begin
                    suite_errors = suite_errors + 1;
                    $display("  FAIL  %0s: f%0d expected 0x%016h, got 0x%016h", suite, i, exp_f[i], got64);
                end
            end
            for (g = 0; g < ngroups; g = g + 1)
                $display("  %0s  %0s/%0s (%0d words)", (group_bad[g] == 0) ? "PASS" : "FAIL", suite, group_name[g], group_len[g]);
            if (group_bad[ngroups] != 0)
                $display("  FAIL  %0s/data (%0d words outside the result blocks differ)", suite, group_bad[ngroups]);
            $display("%0s %0s: %0d cycles, %0d errors", (suite_errors == 0) ? "PASS" : "FAIL", suite, cyc, suite_errors);
        end
    endtask

    initial begin
        #1;                                   // let the memories finish their own initial blocks
        if (!$value$plusargs("DIR=%s", dir))      dir    = "tests/core";
        if (!$value$plusargs("MAXCYC=%d", maxcyc)) maxcyc = 200000;
        if ($test$plusargs("VCD")) begin
            $dumpfile("tb_riscv_core.vcd");
            $dumpvars(0, tb_riscv_core);
        end
        total_checks = 0; total_errors = 0; nsuites = 0; nfail_suites = 0;

        $sformat(path, "%0s/suites.txt", dir);
        manifest = $fopen(path, "r");
        if (manifest == 0) begin
            $display("ERROR: cannot open %0s (run from the repository root or pass +DIR=<tests/core path>)", path);
            $finish;
        end
        while ($fscanf(manifest, "%s", suite) == 1) begin
            nsuites = nsuites + 1;
            load_suite;
            run_program;
            check_suite;
            total_errors = total_errors + suite_errors;
            if (suite_errors != 0) nfail_suites = nfail_suites + 1;
        end
        $fclose(manifest);

        $display("----------------------------------------------------------------");
        if (total_errors == 0)
            $display("ALL %0d PROGRAMS PASSED  (%0d checks)", nsuites, total_checks);
        else
            $display("FAILED: %0d of %0d programs have errors (%0d mismatches in %0d checks)", nfail_suites, nsuites, total_errors, total_checks);
        $finish;
    end

endmodule
