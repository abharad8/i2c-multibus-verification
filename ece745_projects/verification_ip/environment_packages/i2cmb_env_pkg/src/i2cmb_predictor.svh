class i2cmb_predictor extends ncsu_component #(wb_transaction);

i2cmb_scoreboard scoreboard_inst;

//Using state machine approach to implement the predictor, so can be used as a reference model to verify the transactiona

// State machine — WRITES only.
// Reads are handled by the generator (which knows the slave responses).
typedef enum {
  IDLE, SAW_START, SAW_ADDR, WR_PHASE, WR_DATA, WR_STOP_WAIT
} pred_state_t;

pred_state_t state;
bit [6:0]    pending_addr;
bit [7:0]    pending_data;

function new(string name="", ncsu_component_base parent=null);
	super.new(name, parent);
	state = IDLE;
endfunction

function void set_scoreboard(i2cmb_scoreboard sb);
	scoreboard_inst = sb;
endfunction

virtual function void nb_put(input wb_transaction trans);
  if (trans.op == wb_transaction::READ)  return;
  if (trans.addr == 2'h0 || trans.addr == 2'h3) return;

	case (state)
		IDLE: begin
		if (trans.addr == 2'h2 && trans.data[2:0] == 3'b100)
			state = SAW_START;
		end
		// state to detect a start
		SAW_START: begin
		if (trans.addr == 2'h1) begin
			pending_addr = trans.data[7:1];
			if (trans.data[0] == 1'b0) state = SAW_ADDR; // write
			else                       state = IDLE;      // read — predictor steps aside
		end
		else if (trans.addr == 2'h2 && trans.data[2:0] == 3'b100)
			state = SAW_START; // repeated start
		end
		//stat to detect the address
		SAW_ADDR: begin
		if (trans.addr == 2'h2 && trans.data[2:0] == 3'b001)
			state = WR_PHASE;
		end
		
		//loading the actual data into the DPR
		WR_PHASE: begin
		if (trans.addr == 2'h1) begin
			pending_data = trans.data;
			state        = WR_DATA;
		end
		end
		//write data
		WR_DATA: begin
		if (trans.addr == 2'h2 && trans.data[2:0] == 3'b001)
			state = WR_STOP_WAIT;
		end
		//master sending STOP command
		WR_STOP_WAIT: begin
		if (trans.addr == 2'h2 && trans.data[2:0] == 3'b101) begin
			emit_write();
			state = IDLE;
		end
		end
	endcase
endfunction

//captures address and data and sends to the scoreboard
function void emit_write();
  i2c_transaction t;
  t         = new("predicted_write");
  t.op      = 0;
  t.addr    = pending_addr;
  t.data    = new[1];
  t.data[0] = pending_data;
  if (scoreboard_inst != null)
    scoreboard_inst.put_expected_write(t);
endfunction

endclass
