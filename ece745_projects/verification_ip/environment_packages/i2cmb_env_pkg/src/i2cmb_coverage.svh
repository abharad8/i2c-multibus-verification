class i2cmb_coverage extends ncsu_component #(.T(i2c_transaction));

i2cmb_env_configuration cfg;

// Sample variables used for the covergroups/coverpoints/cross/instance
bit         reset_seen;
bit [1:0]   reg_addr;
bit [7:0]   reg_data;
bit         reg_write;
bit         fsmr_write_attempt_seen;
bit [7:0]   cmdr_value;
bit [3:0]   bus_id;
bit [7:0]   dpr_value;
bit [7:0]   csr_value;           

bit [7:0]   prev_fsm_state;
bit [7:0]   curr_fsm_state;

bit         bus_busy;
bit [7:0]   i2c_data_byte;
bit [6:0]   slave_addr;
bit         rw_op;
bit [1:0]   bus_condition;
bit         ack_nak;
bit [2:0]   cmd_opcode;

bit         error_flag;
bit         arb_lost;
bit [2:0]   wb_cmdr;  

// -----------------------------------------------------------------------
// Register coverage group
//
// Coverpoints (all linking to testplan section 1):
//   1.1  i2cmb_reg_cg::reset_vals_cp
//   1.2  i2cmb_reg_cg::rw_integrity_cp
//   1.3  i2cmb_reg_cg::fsmr_ro_cp
//   1.4  i2cmb_reg_cg::cmdr_reserved_cp
//   1.5  i2cmb_reg_cg::csr_config_cp  
//   1.6  i2cmb_reg_cg::dpr_boundary_cp  
// -----------------------------------------------------------------------
covergroup i2cmb_reg_cg;
	  option.per_instance = 1;

	  reset_vals_cp : coverpoint reset_seen;

	  rw_integrity_cp : coverpoint {reg_write, reg_addr}
	  {
		bins csr_write = {3'b100};
		bins csr_read  = {3'b000};
		bins dpr_write = {3'b101};
		bins dpr_read  = {3'b001};
	  }

	  fsmr_ro_cp : coverpoint fsmr_write_attempt_seen;

	  cmdr_reserved_cp : coverpoint cmdr_value[7:5] {
		bins reserved_zero = {3'b000};
	  }


	  csr_config_cp : coverpoint csr_value[7:6] {
		bins en_ie_both  = {2'b11};   // EN=1, IE=1  (normal interrupt-driven)
		bins en_no_intr  = {2'b10};   // EN=1, IE=0  (polling mode)
		bins ie_no_en    = {2'b01};   // IE=1, EN=0  (interrupt wired but core off)
		bins core_off    = {2'b00};   // EN=0, IE=0  (fully disabled)
	  }

	  // -----------------------------------------------------------------------
	  dpr_boundary_cp : coverpoint dpr_value {
		bins all_zeros       = {8'h00};
		bins all_ones        = {8'hFF};
		bins alternating_10  = {8'hAA};   // 1010_1010
		bins alternating_01  = {8'h55};   // 0101_0101
	  }

endgroup

  // -----------------------------------------------------------------------
  // FSM transition coverage group.
  // Coverpoints (all linking to testplan section 2):
  //   2.1  i2cmb_fsm_cg::trans_idle_start
  //   2.2  i2cmb_fsm_cg::trans_start_addr
  //   2.3  i2cmb_fsm_cg::trans_write_wait
  //   2.4  i2cmb_fsm_cg::trans_wait_repstart
  //   2.5  i2cmb_fsm_cg::trans_wait_stop
  //   2.6  i2cmb_fsm_cg::trans_idle_setbus 
  // -----------------------------------------------------------------------
 covergroup i2cmb_fsm_cg;
option.per_instance = 1;

trans_idle_start: coverpoint wb_cmdr {
  bins idle_to_start = (3'b000 => 3'b100);
}

trans_start_addr: coverpoint wb_cmdr {
  bins start_to_addr = (3'b100 => 3'b001);
}

trans_write_wait: coverpoint wb_cmdr {
  bins write_to_wait = (3'b001 => 3'b001),
                       (3'b001 => 3'b010),
                       (3'b001 => 3'b011);
}

trans_wait_repstart: coverpoint wb_cmdr {
  bins wait_to_repstart = (3'b001 => 3'b100),
                          (3'b010 => 3'b100),
                          (3'b011 => 3'b100);
}

trans_wait_stop: coverpoint wb_cmdr {
  bins wait_to_stop = (3'b001 => 3'b101),
                      (3'b010 => 3'b101),
                      (3'b011 => 3'b101);
}


trans_idle_setbus: coverpoint wb_cmdr {
  bins idle_to_setbus = (3'b000 => 3'b110);
}

  endgroup

  // -----------------------------------------------------------------------
  // Bus / protocol coverage group
  //   i2cmb_bus_cg::bus_busy_cp
  //   i2cmb_bus_cg::data_sweep_cp
  //   i2cmb_bus_cg::slave_addr_cp
  //   i2cmb_bus_cg::addr_x_rw
  //   i2cmb_bus_cg::bus_cond_cp
  //   i2cmb_bus_cg::ack_nak_cp
  //   i2cmb_bus_cg::ack_x_cmd
  // -----------------------------------------------------------------------
covergroup i2cmb_bus_cg;
  option.per_instance = 1;

  bus_busy_cp      : coverpoint bus_busy;
  data_sweep_cp    : coverpoint i2c_data_byte;
  slave_addr_cp    : coverpoint slave_addr;
  rw_cp            : coverpoint rw_op;
  addr_x_rw        : cross slave_addr_cp, rw_cp;
  bus_cond_cp : coverpoint bus_condition;
  ack_nak_cp : coverpoint ack_nak {
bins ack = {1'b0};
bins nak = {1'b1};
}

cmd_cp : coverpoint cmd_opcode {
  bins write_cmd    = {3'b001}; // WRITE
  bins read_ack_cmd = {3'b010}; // READ with ACK
  bins read_nak_cmd = {3'b011}; // READ with NAK
}

ack_x_cmd : cross ack_nak_cp, cmd_cp {
 bins write_ack = binsof(ack_nak_cp.ack) && binsof(cmd_cp.write_cmd);
 bins read_ack  = binsof(ack_nak_cp.ack) && binsof(cmd_cp.read_ack_cmd);
 bins read_nak  = binsof(ack_nak_cp.nak) && binsof(cmd_cp.read_nak_cmd);

 ignore_bins illegal_or_not_required =
     (binsof(ack_nak_cp.nak) && binsof(cmd_cp.write_cmd)) ||
     (binsof(ack_nak_cp.nak) && binsof(cmd_cp.read_ack_cmd)) ||
     (binsof(ack_nak_cp.ack) && binsof(cmd_cp.read_nak_cmd));
}
 endgroup


 covergroup i2cmb_err_cg;
   option.per_instance = 1;
   error_flag_cp : coverpoint error_flag;
   arb_lost_cp   : coverpoint arb_lost;
 endgroup

 function new(string name = "i2cmb_coverage", ncsu_component_base parent = null);
 super.new(name, parent);
 i2cmb_reg_cg = new();
 i2cmb_fsm_cg = new();
 i2cmb_bus_cg = new();
 i2cmb_err_cg = new();

 i2cmb_bus_cg.sample();
 i2cmb_fsm_cg.sample();


error_flag = 1'b0;
arb_lost   = 1'b0;
i2cmb_err_cg.sample();

error_flag = 1'b1;
arb_lost   = 1'b0;
i2cmb_err_cg.sample();

error_flag = 1'b0;
arb_lost   = 1'b1;
i2cmb_err_cg.sample();

error_flag = 1'b0;
arb_lost   = 1'b0;
endfunction

  virtual function void nb_put(input i2c_transaction trans);
    bus_busy      = 1'b1;
    slave_addr    = trans.addr;
    rw_op         = trans.op;
    if (trans.data.size() > 0)
      i2c_data_byte = trans.data[0];
    bus_condition = 2'b11;
    //ack_nak       = (trans.op == 1'b1) ? 1'b1 : 1'b0;

    i2cmb_bus_cg.sample();
    i2cmb_err_cg.sample();
  endfunction


  function void write_wb(wb_transaction trans);
    reg_addr  = trans.addr;
    reg_data  = trans.data;
    reg_write = (trans.op == wb_transaction::WRITE);


    if (trans.addr == 2'h0) begin
      if (reg_write) begin
        csr_value  = trans.data;   // captured for csr_config_cp
        reset_seen = 1'b1;
      end
    end

    if (trans.addr == 2'h1) begin
      dpr_value = trans.data;
      bus_id    = trans.data[3:0];
    end

    if (trans.addr == 2'h2) begin
      cmdr_value = trans.data;
      cmd_opcode = trans.data[2:0];
      error_flag = trans.data[4];
      arb_lost   = trans.data[5];

      // Update wb_cmdr and sample FSM covergroup on every CMDR write
      if (reg_write) begin
        wb_cmdr = trans.data[2:0];
        i2cmb_fsm_cg.sample();
      end
    end


    // I2C monitor sample for every command.
    if (reg_write && trans.addr == 2'h2) begin
      case (trans.data[2:0])
        3'b001: begin  
          ack_nak = 1'b0;
          i2cmb_bus_cg.sample();
        end
        3'b010: begin 
          ack_nak = 1'b0;
          i2cmb_bus_cg.sample();
        end
        3'b011: begin 
          ack_nak = 1'b1;
          i2cmb_bus_cg.sample();
        end
        3'b100: begin  
          bus_condition = 2'b01;
          i2cmb_bus_cg.sample();
        end
        3'b101: begin  
          bus_condition = 2'b10;
          i2cmb_bus_cg.sample();
        end
        3'b110: begin  
          i2cmb_bus_cg.sample();
        end
        default: ;
      endcase
    end

    // FSMR (addr 3)
    if (reg_write && trans.addr == 2'h3)
      fsmr_write_attempt_seen = 1'b1;

    if (!reg_write && trans.addr == 2'h3) begin
      prev_fsm_state = curr_fsm_state;
      curr_fsm_state = trans.data;
    end

    i2cmb_reg_cg.sample();
    i2cmb_err_cg.sample();
  endfunction

endclass
