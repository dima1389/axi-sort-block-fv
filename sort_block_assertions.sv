// =============================================================================
// Sort Block - SVA Assertions, Assumptions, and Cover Properties
// =============================================================================
//
// Formal verification environment for the sort_block design.
//
// Structure:
//   1. Helper signals   (shadow input copy, sortedness checks, permutation checks)
//   2. ASSUME properties (input constraints for the formal solver)
//   3. ASSERT properties (invariants and functional correctness)
//   4. COVER properties  (reachability of desired scenarios)
//
// Key verification points:
//   - Sortedness:   output sequence is sorted in the requested direction
//   - Permutation:  output contains the same elements as input (sum + XOR checks)
//   - Duplicates:   dup_nums matches the true duplicate count
//   - AXI protocol: tvalid/tready/tlast behavior
//   - Stability:    output data remains stable while waiting for tready
// =============================================================================

module sort_block_assertions #(
    parameter N  = 8,
    parameter DW = 16
) (
    input logic                         clk,
    input logic                         rst_n,

    // AXI Stream input
    input logic                         ain_tvalid,
    input logic                         ain_tready,
    input logic [2*DW-1:0]              ain_tdata,
    input logic                         ain_tlast,

    // AXI Stream output
    input logic                         aout_tvalid,
    input logic                         aout_tready,
    input logic [2*DW-1:0]              aout_tdata,
    input logic                         aout_tlast,

    // Control and status
    input logic                         sort_dir,
    input logic [$clog2(N):0]           dup_nums,

    // Internal DUT signals
    input logic [2:0]                   state,
    input logic [DW-1:0]                mem [0:N-1],
    input logic [$clog2(N/2)-1:0]       load_cnt,
    input logic [$clog2(N/2)-1:0]       out_cnt,
    input logic [$clog2(N)-1:0]         sort_pass,
    input logic                         sort_dir_r
);

    // =========================================================================
    // Local parameters (must match the DUT)
    // =========================================================================
    localparam HALF     = N / 2;
    localparam PAIR_W   = $clog2(HALF);
    localparam PASS_W   = $clog2(N);
    localparam PAIR_MAX = HALF - 1;
    localparam PASS_MAX = N - 1;
    localparam SUM_W    = DW + $clog2(N) + 1;   // Width for sum of all elements

    // State constants (must match DUT enum values)
    localparam [2:0] S_IDLE   = 3'd0;
    localparam [2:0] S_LOAD   = 3'd1;
    localparam [2:0] S_SORT   = 3'd2;
    localparam [2:0] S_CALC   = 3'd3;
    localparam [2:0] S_OUTPUT = 3'd4;

    // =========================================================================
    // Default clocking and disable condition
    // =========================================================================
    default clocking cb @(posedge clk); endclocking
    default disable iff (!rst_n);

    // =========================================================================
    // HELPER SIGNALS: Shadow array for permutation checks
    // =========================================================================
    // Input data is copied into a shadow array during IDLE and LOAD.
    // In OUTPUT, shadow and mem are compared for permutation properties.
    // =========================================================================
    logic [DW-1:0] input_shadow [0:N-1];
    wire ain_handshake = ain_tvalid && ain_tready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < N; i++)
                input_shadow[i] <= '0;
        end else begin
            if (state == S_IDLE && ain_handshake) begin
                input_shadow[0] <= ain_tdata[DW-1:0];
                input_shadow[1] <= ain_tdata[2*DW-1:DW];
            end else if (state == S_LOAD && ain_handshake) begin
                input_shadow[{load_cnt, 1'b0}] <= ain_tdata[DW-1:0];
                input_shadow[{load_cnt, 1'b1}] <= ain_tdata[2*DW-1:DW];
            end
        end
    end

    // =========================================================================
    // HELPER SIGNALS: Permutation checks (sum and XOR)
    // =========================================================================
    // If output is a permutation of input, then:
    //   sum(input) == sum(output)  and  xor(input) == xor(output)
    // Together these checks provide high confidence.
    // =========================================================================
    logic [SUM_W-1:0] shadow_sum, mem_sum;
    logic [DW-1:0]    shadow_xor, mem_xor;

    always_comb begin
        shadow_sum = '0;
        mem_sum    = '0;
        shadow_xor = '0;
        mem_xor    = '0;
        for (int i = 0; i < N; i++) begin
            shadow_sum = shadow_sum + SUM_W'(input_shadow[i]);
            mem_sum    = mem_sum    + SUM_W'(mem[i]);
            shadow_xor = shadow_xor ^ input_shadow[i];
            mem_xor    = mem_xor    ^ mem[i];
        end
    end

    // =========================================================================
    // HELPER SIGNALS: Sortedness check
    // =========================================================================
    logic is_sorted;

    always_comb begin
        is_sorted = 1'b1;
        for (int i = 0; i < N-1; i++) begin
            if (sort_dir_r) begin
                // Ascending: mem[i] <= mem[i+1]
                if (mem[i] > mem[i+1]) is_sorted = 1'b0;
            end else begin
                // Descending: mem[i] >= mem[i+1]
                if (mem[i] < mem[i+1]) is_sorted = 1'b0;
            end
        end
    end

    // =========================================================================
    // HELPER SIGNALS: Expected duplicate count
    // =========================================================================
    logic [$clog2(N):0] expected_dups;

    always_comb begin
        expected_dups = '0;
        for (int i = 1; i < N; i++) begin
            if (mem[i] == mem[i-1])
                expected_dups = expected_dups + 1;
        end
    end

    // =========================================================================
    //  ASSUME properties (input constraints)
    // =========================================================================

    // In LOAD state, ain_tvalid must be active (continuous loading)
    asm_load_continuous: assume property (
        (state == S_LOAD) |-> ain_tvalid
    );

    // ain_tlast must not be active in IDLE (at least 2 pairs required for N >= 4)
    asm_no_tlast_idle: assume property (
        (state == S_IDLE) |-> !ain_tlast
    );

    // ain_tlast is asserted exactly on the final pair in LOAD
    asm_tlast_at_end: assume property (
        (state == S_LOAD && ain_tvalid) |->
            (ain_tlast == (load_cnt == PAIR_W'(PAIR_MAX)))
    );

    // During IDLE, ain_tvalid must eventually assert (liveness)
    asm_eventual_valid: assume property (
        (state == S_IDLE) |-> ##[0:10] ain_tvalid
    );

    // =========================================================================
    //  ASSERT properties - functional correctness
    // =========================================================================

    // Sortedness: memory must be sorted in OUTPUT
    ast_sorted: assert property (
        (state == S_OUTPUT) |-> is_sorted
    );

    // Permutation (sum): sum(input) == sum(output)
    ast_perm_sum: assert property (
        (state == S_OUTPUT) |-> (shadow_sum == mem_sum)
    );

    // Permutation (XOR): XOR(input) == XOR(output)
    ast_perm_xor: assert property (
        (state == S_OUTPUT) |-> (shadow_xor == mem_xor)
    );

    // Duplicate count: dup_nums matches the true count
    ast_dup_count: assert property (
        (state == S_OUTPUT) |-> (dup_nums == expected_dups)
    );

    // =========================================================================
    //  ASSERT properties - AXI Stream protocol
    // =========================================================================

    // aout_tvalid is active only in OUTPUT
    ast_aout_valid_only_output: assert property (
        aout_tvalid |-> (state == S_OUTPUT)
    );

    // ain_tready is active only in IDLE or LOAD
    ast_ain_ready_only_idle_load: assert property (
        ain_tready |-> (state == S_IDLE || state == S_LOAD)
    );

    // aout_tlast is active only on the final output cycle
    ast_aout_tlast_correct: assert property (
        aout_tlast |-> (state == S_OUTPUT && out_cnt == PAIR_W'(PAIR_MAX))
    );

    // Output data stability: when tvalid is high and tready is low,
    // data and tvalid must remain stable until next cycle
    ast_out_data_stable: assert property (
        (aout_tvalid && !aout_tready) |=>
            ($stable(aout_tdata) && aout_tvalid)
    );

    // aout_tlast remains stable while waiting for handshake
    ast_out_tlast_stable: assert property (
        (aout_tvalid && !aout_tready) |=> $stable(aout_tlast)
    );

    // =========================================================================
    //  ASSERT properties - state machine invariants
    // =========================================================================

    // State is always valid
    ast_state_valid: assert property (
        state <= S_OUTPUT
    );

    // =========================================================================
    //  COVER properties - reachability of key scenarios
    // =========================================================================

    // Complete transaction with ascending sorting
    cov_ascending: cover property (
        (state == S_OUTPUT && sort_dir_r == 1'b1)
    );

    // Complete transaction with descending sorting
    cov_descending: cover property (
        (state == S_OUTPUT && sort_dir_r == 1'b0)
    );

    // Transaction with duplicates
    cov_has_dups: cover property (
        (state == S_OUTPUT && dup_nums > 0)
    );

    // Transaction without duplicates
    cov_no_dups: cover property (
        (state == S_OUTPUT && dup_nums == 0)
    );

    // Output completion (final output cycle)
    cov_output_complete: cover property (
        (aout_tvalid && aout_tready && aout_tlast)
    );

    // Return to IDLE after a complete transaction
    cov_back_to_idle: cover property (
        (state == S_OUTPUT) ##[1:$] (state == S_IDLE)
    );

endmodule
