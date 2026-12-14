// serializer.v - 10:1 serialiser
// Shift register on the bit clock (10x symbol rate). Loads sym when load
// is high (every 10th clock), otherwise shifts left. sout = sreg[9], so
// bits leave as a b c d e i f g h j.
module serializer (
    input  wire       clk,       // bit clock
    input  wire       rst,
    input  wire       load,
    input  wire [9:0] sym,       // sym[9] = a
    input  wire       sym_valid,
    output wire       sout,
    output reg        sout_valid
);
    reg [9:0] sreg;

    always @(posedge clk) begin
        if (rst) begin
            sreg       <= 10'b0;
            sout_valid <= 1'b0;
        end else if (load) begin
            sreg       <= sym;
            sout_valid <= sym_valid;
        end else begin
            sreg       <= {sreg[8:0], 1'b0};
        end
    end

    assign sout = sreg[9];
endmodule
