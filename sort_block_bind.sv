// =============================================================================
// Sort Block - Bind Directive
// =============================================================================
//
// Binds the sort_block_assertions module to the sort_block RTL model.
// Uses .* for automatic name-based signal connections:
//   - Module ports: clk, rst_n, ain_*, aout_*, sort_dir, dup_nums
//   - Internal signals: state, mem, load_cnt, out_cnt, sort_pass, sort_dir_r
//
// Parameters N and DW are propagated from sort_block to sort_block_assertions.
// =============================================================================

bind sort_block sort_block_assertions #(.N(N), .DW(DW)) u_assertions (.*);
