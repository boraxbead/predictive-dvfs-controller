module dvfs_demo #(
    parameter int WINDOW = 8,
    parameter int MID_MIN = 3,
    parameter int HIGH_MIN = 7
)(
    input  logic clk, rst,
    input  logic accepted,            // One request admitted this cycle
    input  logic [15:0] queued,        // Requests waiting to be issued
    input  logic drained,              // All issued transfers have completed
    input  logic voltage_done, phy_done, // Acknowledgments for the current request
    output logic issue_enable,
    output logic voltage_req, phy_req,
    output logic [1:0] target_opp, active_opp
);
    localparam logic [1:0] LOW = 0, MID = 1, HIGH = 2;
    typedef enum logic [2:0] {RUN, DRAIN, VOLT_UP, CLOCK_CHANGE, VOLT_DOWN} state_t;
    state_t state;
    int unsigned cycle_count, request_count, arrivals, demand;
    logic [1:0] predicted_opp;

    assign arrivals = request_count + (accepted ? 1 : 0);
    assign demand = (arrivals > {16'b0, queued}) ? arrivals : {16'b0, queued};
    assign predicted_opp = (demand >= HIGH_MIN) ? HIGH :
                           (demand >= MID_MIN)  ? MID : LOW;
    assign issue_enable = (state == RUN);
    assign voltage_req = (state == VOLT_UP || state == VOLT_DOWN);
    assign phy_req = (state == CLOCK_CHANGE);

    // Count on a fixed reference clock so changing the PHY rate
    // does not change the length of the observation window.
    always_ff @(posedge clk) begin
        if (rst) begin
            cycle_count <= 0;
            request_count <= 0;
        end else if (cycle_count == WINDOW - 1) begin
            cycle_count <= 0;
            request_count <= 0;
        end else begin
            cycle_count <= cycle_count + 1;
            request_count <= arrivals;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= RUN;
            active_opp <= LOW;
            target_opp <= LOW;
        end else begin
            case (state)
                RUN: if (cycle_count == WINDOW - 1 && predicted_opp != active_opp) begin
                    target_opp <= predicted_opp;
                    state <= DRAIN;
                end
                DRAIN: if (drained) begin
                    if (target_opp > active_opp) state <= VOLT_UP;
                    else                         state <= CLOCK_CHANGE;
                end
                VOLT_UP: if (voltage_done) state <= CLOCK_CHANGE;
                CLOCK_CHANGE: if (phy_done) begin
                    if (target_opp < active_opp) state <= VOLT_DOWN;
                    else begin
                        active_opp <= target_opp;
                        state <= RUN;
                    end
                end
                VOLT_DOWN: if (voltage_done) begin
                    active_opp <= target_opp;
                    state <= RUN;
                end
                default: state <= DRAIN;
            endcase
        end
    end
endmodule
