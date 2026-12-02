`timescale 1ns/1ps

module power_logic (
input wire [3:0] requests,
input wire [1:0] limit_sel,
output wire [10:0] requested_watts,
output reg [10:0] limit_watts,
output reg [3:0] allowed,
output reg [10:0] allowed_watts,
output wire overload
);

reg [10:0] remaining_watts;

// Calculate the total requested power
power_calc requested_power (
.loads(requests),
.watts(requested_watts)
);

// Detect whether demand exceeds the available limit
assign overload = (requested_watts > limit_watts);

always @(*) begin

// Select the available power limit
case (limit_sel)
2'b00: limit_watts = 11'd300;
2'b01: limit_watts = 11'd600;
2'b10: limit_watts = 11'd900;
2'b11: limit_watts = 11'd1200;
default: limit_watts = 11'd0;
endcase

// Initially, no appliances are allocated
allowed = 4'b0000;
remaining_watts = limit_watts;

// Priority 1: Light
if (requests[0] && remaining_watts >= 11'd100) begin
allowed[0] = 1'b1;
remaining_watts = remaining_watts - 11'd100;
end

// Priority 2: Refrigerator
if (requests[1] && remaining_watts >= 11'd200) begin
allowed[1] = 1'b1;
remaining_watts = remaining_watts - 11'd200;
end

// Priority 3: Television
if (requests[2] && remaining_watts >= 11'd300) begin
allowed[2] = 1'b1;
remaining_watts = remaining_watts - 11'd300;
end

// Priority 4: Heater
if (requests[3] && remaining_watts >= 11'd500) begin
allowed[3] = 1'b1;
remaining_watts = remaining_watts - 11'd500;
end

// Calculate total allocated power
allowed_watts = limit_watts - remaining_watts;

end

endmodule