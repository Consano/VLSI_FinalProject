// tb_tx.v - self-checking testbench for the 8B/10B encoder + serialiser
// Sends N random bytes (default 20,000) through tx_top, with K.28.5 at the
// start and every COMMA_EVERY bytes, and checks the serial output:
//   Run length : max 5 identical bits, including across symbols
//   Disparity  : RD = +-1 at every symbol boundary, each 6b/4b word is
//                0 or +-2, bit-level running sum within +-3 (the brief's
//                +-2 only holds at symbol boundaries)
//   Round trip : every symbol decodes to the byte/K that was sent
//   Comma      : K.28.5 = 0011111010 (RD-1) / 1100000101 (RD+1), and the
//                7-bit comma pattern appears nowhere else in the stream
//   Known-answer vectors hand-worked from the tables
// Also reports byte coverage at each RD and writes the first PWL_BITS
// serial bits to stim_pwl.inc for LTspice.
// Any error ends the run with $fatal (non-zero exit), otherwise PASS.
//
// Run:      iverilog -g2012 -o tb.vvp tb_tx.v tx_top.v enc_8b10b.v
//               enc_5b6b.v enc_3b4b.v serializer.v dec_8b10b.v
//           vvp tb.vvp [+N=20000] [+SEED=1]
// Part B:   vvp tb.vvp +N=300 +COMMA=20 +PWLBITS=2900
`timescale 1ns/1ps
module tb_tx;
    integer COMMA_EVERY = 997;      // prime, so commas land at both RDs
    integer PWL_BITS    = 600;      // bits exported for LTspice
    localparam MAXQ        = 1 << 16;

    integer N    = 20000;
    integer SEED = 1;

    reg        clk = 0, rst = 1;
    reg  [7:0] din = 8'h00;
    reg        kin = 1'b0;
    wire       take, sout, sout_valid, sym_start, rd;

    tx_top dut (.clk(clk), .rst(rst), .din(din), .k(kin), .take(take),
                .sout(sout), .sout_valid(sout_valid), .sym_start(sym_start),
                .rd(rd));

    always #0.5 clk = ~clk;          // 1 ns bit period (arbitrary time base)

    integer errors = 0;
    reg [8:0] exp_q [0:MAXQ-1];      // {k, byte} in send order
    integer n_sent = 0, n_rx = 0;

    task fail(input [8*64-1:0] what, input integer idx);
        begin
            errors = errors + 1;
            if (errors <= 20)
                $display("ERROR @symbol %0d : %0s", idx, what);
        end
    endtask

    // Stimulus: next byte presented right after each take edge.
    reg [7:0] rnd;
    always @(posedge clk) begin
        if (!rst && take && n_sent < N) begin
            exp_q[n_sent % MAXQ] <= {kin, din};
            n_sent <= n_sent + 1;
            if ((n_sent + 1) % COMMA_EVERY == 0) begin
                din <= 8'hBC; kin <= 1'b1;            // K.28.5
            end else begin
                rnd  = $random(SEED);
                din <= rnd;   kin <= 1'b0;
            end
        end
    end

    // Receiver-side checks
    reg  [9:0] rx_sym;
    reg  [9:0] cur;          // symbol being assembled
    integer    bitn;         // bit index within the current symbol
    integer    rds;          // ones - zeros, starts at -1 (RD-1)
    integer    rds_start;    // rds at the start of the current symbol
    integer    run_len, max_run;
    reg        last_bit;
    integer    rds_min, rds_max;
    reg  [6:0] win;          // last 7 bits, for comma scanning
    integer    bits_seen;
    integer    commas_tx, commas_seen, commas_ok;
    reg        cov [0:511];  // {rd_start, byte} seen, data only
    integer    pwl_fd;
    reg        prev_pwl;
    integer    i, d6, d4, ones;

    wire [7:0] dec_byte;
    wire       dec_k, dec_err;
    dec_8b10b u_dec (.sym(rx_sym), .dout(dec_byte), .k(dec_k),
                     .code_err(dec_err));

    function integer popcount10(input [9:0] v);
        integer j;
        begin
            popcount10 = 0;
            for (j = 0; j < 10; j = j + 1) popcount10 = popcount10 + v[j];
        end
    endfunction

    initial begin
        bitn = 0; rds = -1; rds_start = -1; run_len = 0; max_run = 0;
        last_bit = 1'bx; rds_min = -1; rds_max = -1; win = 7'b0;
        bits_seen = 0; commas_tx = 0; commas_seen = 0; commas_ok = 0;
        for (i = 0; i < 512; i = i + 1) cov[i] = 1'b0;
    end

    // Sample mid-bit on negedge
    always @(negedge clk) begin
        if (sout_valid && n_rx < N) begin
            if (sym_start) begin
                bitn = 0;
                rds_start = rds;
            end

            // Run length
            if (bits_seen > 0 && sout === last_bit) run_len = run_len + 1;
            else                                    run_len = 1;
            last_bit = sout;
            if (run_len > max_run) max_run = run_len;
            if (run_len > 5) fail("run length > 5", n_rx);

            // Bit-level running sum
            rds = rds + (sout ? 1 : -1);
            if (rds < rds_min) rds_min = rds;
            if (rds > rds_max) rds_max = rds;
            if (rds > 3 || rds < -3) fail("running sum outside +-3", n_rx);

            // Comma pattern only allowed at bit 6 of a K.28.5
            win = {win[5:0], sout};
            if (bits_seen >= 6 && (win == 7'b0011111 || win == 7'b1100000)) begin
                commas_seen = commas_seen + 1;
                if (!(bitn == 6 && exp_q[n_rx % MAXQ] == {1'b1, 8'hBC}))
                    fail("comma pattern outside a K.28.5 (misaligned/false comma)", n_rx);
            end

            // PWL export, times as k*Tb so LTspice can sweep the bit rate
            if (bits_seen == 0) begin
                pwl_fd = $fopen("stim_pwl.inc", "w");
                $fdisplay(pwl_fd, "* Auto-generated by tb_tx.v : first %0d bits of the 8B/10B serial stream", PWL_BITS);
                $fdisplay(pwl_fd, "* Needs .param Tb (bit period), Tr (edge time), VDD. Use .step param Tb ... to sweep rate.");
                $fdisplay(pwl_fd, "Vdata din 0 PWL(0 %0s", sout ? "{VDD}" : "0");
                prev_pwl = sout;
            end else if (bits_seen < PWL_BITS && sout !== prev_pwl) begin
                $fdisplay(pwl_fd, "+ {%0d*Tb} %0s {%0d*Tb+Tr} %0s", bits_seen,
                          prev_pwl ? "{VDD}" : "0", bits_seen, sout ? "{VDD}" : "0");
                prev_pwl = sout;
            end
            if (bits_seen == PWL_BITS) begin
                $fdisplay(pwl_fd, "+ {%0d*Tb} %0s)", PWL_BITS, prev_pwl ? "{VDD}" : "0");
                $fclose(pwl_fd);
            end

            bits_seen = bits_seen + 1;
            cur[9 - bitn] = sout;      // first bit received = a = sym[9]
            bitn = bitn + 1;

            // End of symbol
            if (bitn == 10) begin
                rx_sym = cur;
                #0.01;                 // let the decoder settle

                // RD at boundary and per sub-block
                if (rds != -1 && rds != 1)
                    fail("RD not +-1 at symbol boundary", n_rx);
                d6 = 2*(cur[9]+cur[8]+cur[7]+cur[6]+cur[5]+cur[4]) - 6;
                d4 = 2*(cur[3]+cur[2]+cur[1]+cur[0]) - 4;
                if (d6 != 0 && d6 != 2 && d6 != -2) fail("6b sub-block disparity", n_rx);
                if (d4 != 0 && d4 != 2 && d4 != -2) fail("4b sub-block disparity", n_rx);
                if (rds_start == 1 && (rds - rds_start) > 0)
                    fail("symbol raised disparity from RD+1", n_rx);
                if (rds_start == -1 && (rds - rds_start) < 0)
                    fail("symbol lowered disparity from RD-1", n_rx);

                // Round trip
                if (dec_err) fail("invalid code word", n_rx);
                if ({dec_k, dec_byte} !== exp_q[n_rx % MAXQ]) begin
                    fail("round-trip mismatch", n_rx);
                    if (errors <= 20)
                        $display("        sent k=%b %h, symbol %b_%b, decoded k=%b %h",
                                 exp_q[n_rx % MAXQ][8], exp_q[n_rx % MAXQ][7:0],
                                 cur[9:4], cur[3:0], dec_k, dec_byte);
                end

                // K.28.5 bit pattern
                if (exp_q[n_rx % MAXQ] == {1'b1, 8'hBC}) begin
                    commas_tx = commas_tx + 1;
                    if ((rds_start == -1 && cur == 10'b0011111010) ||
                        (rds_start ==  1 && cur == 10'b1100000101))
                        commas_ok = commas_ok + 1;
                    else
                        fail("K.28.5 bit pattern wrong", n_rx);
                end else begin
                    cov[{rds_start == 1, exp_q[n_rx % MAXQ][7:0]}] = 1'b1;
                end

                n_rx = n_rx + 1;
                bitn = 0;
            end
        end
    end

    // Known-answer vectors, worked by hand from the brief's tables
    // (separate encoder instance, independent of the decoder)
    reg  [7:0] kat_byte;  reg kat_k, kat_rd;
    wire [5:0] kat6;      wire [3:0] kat4;  wire kat_mid, kat_out;
    enc_5b6b k5 (.edcba(kat_byte[4:0]), .k(kat_k), .rd_in(kat_rd),
                 .abcdei(kat6), .rd_out(kat_mid));
    enc_3b4b k3 (.hgf(kat_byte[7:5]), .x(kat_byte[4:0]), .k(kat_k),
                 .rd_in(kat_mid), .fghj(kat4), .rd_out(kat_out));

    integer kat_n = 0, kat_pass = 0;
    task kat(input [8*12-1:0] name, input k_, input rd_, input [7:0] b,
             input [9:0] want, input want_rd);
        begin
            kat_byte = b; kat_k = k_; kat_rd = rd_;
            #0.01;
            kat_n = kat_n + 1;
            if ({kat6, kat4} === want && kat_out === want_rd)
                kat_pass = kat_pass + 1;
            else begin
                errors = errors + 1;
                $display("ERROR KAT %0s RD%0s: got %b_%b (RD%0s), want %b_%b (RD%0s)",
                         name, rd_ ? "+" : "-", kat6, kat4, kat_out ? "+" : "-",
                         want[9:4], want[3:0], want_rd ? "+" : "-");
            end
        end
    endtask

    initial begin
        if ($value$plusargs("N=%d", N))       ;
        if ($value$plusargs("SEED=%d", SEED)) ;
        if ($value$plusargs("COMMA=%d", COMMA_EVERY)) ;
        if ($value$plusargs("PWLBITS=%d", PWL_BITS)) ;
        if (PWL_BITS > 10*N - 10) PWL_BITS = 10*N - 10;
        if (N > MAXQ) N = MAXQ;

        $display("=== 8B/10B serialiser testbench : N=%0d bytes, seed=%0d, K.28.5 every %0d ===", N, SEED, COMMA_EVERY);

        //   name           K  RD   byte    a b c d e i f g h j    RD after
        kat("D.00.0",       0, 0, 8'h00, 10'b100111_0100, 0); // +2 then -2
        kat("D.00.0",       0, 1, 8'h00, 10'b011000_1011, 1); // -2 then +2
        kat("D.21.5",       0, 0, 8'hB5, 10'b101010_1010, 0); // fully neutral
        kat("D.21.5",       0, 1, 8'hB5, 10'b101010_1010, 1);
        kat("D.10.2",       0, 0, 8'h4A, 10'b010101_0101, 0);
        kat("D.07.3",       0, 0, 8'h67, 10'b111000_1100, 0); // balanced but RD-dependent
        kat("D.07.3",       0, 1, 8'h67, 10'b000111_0011, 1); // balanced but RD-dependent
        kat("D.31.7",       0, 0, 8'hFF, 10'b101011_0001, 0); // P7 after RD flips to +
        kat("D.17.7",       0, 0, 8'hF1, 10'b100011_0111, 1); // A7, RD-1, x=17
        kat("D.17.7",       0, 1, 8'hF1, 10'b100011_0001, 0); // P7 at RD+1
        kat("D.11.7",       0, 1, 8'hEB, 10'b110100_1000, 0); // A7, RD+1, x=11
        kat("D.11.7",       0, 0, 8'hEB, 10'b110100_1110, 1); // P7 at RD-1
        kat("D.23.4",       0, 1, 8'h97, 10'b000101_1101, 1); // D.23 RD+ (-2), x.4 at RD- (+2)
        kat("K.28.5",       1, 0, 8'hBC, 10'b001111_1010, 1); // comma, RD-1
        kat("K.28.5",       1, 1, 8'hBC, 10'b110000_0101, 0); // comma, RD+1
        $display("Known-answer vectors : %0d / %0d pass", kat_pass, kat_n);

        // first byte is a comma, as on a real link
        din = 8'hBC; kin = 1'b1;
        repeat (3) @(posedge clk);
        rst <= 1'b0;

        wait (n_rx == N);
        @(negedge clk);
        summary;
    end

    task summary;
        integer cm, cp;
        begin
            cm = 0; cp = 0;
            for (i = 0;   i < 256; i = i + 1) cm = cm + cov[i];
            for (i = 256; i < 512; i = i + 1) cp = cp + cov[i];
            $display("");
            $display("Symbols checked      : %0d (%0d serial bits)", n_rx, bits_seen);
            $display("Longest run          : %0d bits (limit 5)", max_run);
            $display("Running sum range    : %0d .. %0d (boundaries always +-1)", rds_min, rds_max);
            $display("K.28.5 sent / correct: %0d / %0d", commas_tx, commas_ok);
            $display("Comma patterns seen  : %0d (all at K.28.5 positions)", commas_seen);
            $display("Data coverage        : %0d/256 bytes at RD-1, %0d/256 at RD+1", cm, cp);
            $display("PWL stimulus         : stim_pwl.inc (%0d bits)", PWL_BITS);
            $display("Errors               : %0d", errors);
            if (errors == 0 && commas_ok == commas_tx && commas_seen == commas_tx) begin
                $display("RESULT: PASS");
                $finish;
            end else begin
                $display("RESULT: FAIL");
                $fatal(1, "testbench detected %0d error(s)", errors);
            end
        end
    endtask

    // watchdog
    initial begin
        #(20.0 * N + 1000);
        $fatal(1, "TIMEOUT: only %0d of %0d symbols received", n_rx, N);
    end
endmodule
