// dec_8b10b.v - 8B/10B decoder (combinational, optional per the brief)
// Inverts the encoder tables for round-trip checking in the testbench.
// sym[9] = a (first bit received). Both RD columns map to the same value,
// so RD is not needed here (disparity is checked in the testbench).
// code_err = 6b or 4b word not in the tables.
module dec_8b10b (
    input  wire [9:0] sym,
    output reg  [7:0] dout,
    output reg        k,
    output reg        code_err
);
    wire [5:0] b6 = sym[9:4];
    wire [3:0] b4 = sym[3:0];
    reg  [4:0] x;
    reg  [2:0] y;
    reg        e6, e4;
    reg  [3:0] b4x;

    always @* begin
        e6 = 1'b0;
        k  = 1'b0;
        // 6b -> 5b, both RD columns
        case (b6)
            6'b100111, 6'b011000: x = 5'd0;
            6'b011101, 6'b100010: x = 5'd1;
            6'b101101, 6'b010010: x = 5'd2;
            6'b110001:            x = 5'd3;
            6'b110101, 6'b001010: x = 5'd4;
            6'b101001:            x = 5'd5;
            6'b011001:            x = 5'd6;
            6'b111000, 6'b000111: x = 5'd7;
            6'b111001, 6'b000110: x = 5'd8;
            6'b100101:            x = 5'd9;
            6'b010101:            x = 5'd10;
            6'b110100:            x = 5'd11;
            6'b001101:            x = 5'd12;
            6'b101100:            x = 5'd13;
            6'b011100:            x = 5'd14;
            6'b010111, 6'b101000: x = 5'd15;
            6'b011011, 6'b100100: x = 5'd16;
            6'b100011:            x = 5'd17;
            6'b010011:            x = 5'd18;
            6'b110010:            x = 5'd19;
            6'b001011:            x = 5'd20;
            6'b101010:            x = 5'd21;
            6'b011010:            x = 5'd22;
            6'b111010, 6'b000101: x = 5'd23;
            6'b110011, 6'b001100: x = 5'd24;
            6'b100110:            x = 5'd25;
            6'b010110:            x = 5'd26;
            6'b110110, 6'b001001: x = 5'd27;
            6'b001110:            x = 5'd28;
            6'b101110, 6'b010001: x = 5'd29;
            6'b011110, 6'b100001: x = 5'd30;
            6'b101011, 6'b010100: x = 5'd31;
            6'b001111, 6'b110000: begin x = 5'd28; k = 1'b1; end // K.28
            default:              begin x = 5'd0;  e6 = 1'b1; end
        endcase

        // 4b -> 3b. After K.28 at RD+1 (110000) the K.x.y codes are the
        // complements of the D.x.y codes, so invert before the lookup.
        b4x = (k && b6 == 6'b110000) ? ~b4 : b4;
        e4  = 1'b0;
        case (b4x)
            4'b1011, 4'b0100: y = 3'd0;
            4'b1001:          y = 3'd1;
            4'b0101:          y = 3'd2;
            4'b1100, 4'b0011: y = 3'd3;
            4'b1101, 4'b0010: y = 3'd4;
            4'b1010:          y = 3'd5;
            4'b0110:          y = 3'd6;
            4'b1110, 4'b0001,              // D.x.P7
            4'b0111, 4'b1000: y = 3'd7;    // D.x.A7
            default:          begin y = 3'd0; e4 = 1'b1; end
        endcase

        dout     = {y, x};
        code_err = e6 | e4;
    end
endmodule
