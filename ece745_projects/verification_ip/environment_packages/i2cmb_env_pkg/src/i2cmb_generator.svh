class i2cmb_generator extends ncsu_component;

wb_agent  wb_agent_inst;
i2c_agent i2c_agent_inst;
i2cmb_env_configuration configuration;
i2cmb_scoreboard scoreboard_inst;

function new(string name="", ncsu_component_base parent=null);
  super.new(name, parent);
endfunction

function void set_agent(wb_agent wb_agt, i2c_agent i2c_agt);
  this.wb_agent_inst  = wb_agt;
  this.i2c_agent_inst = i2c_agt;
endfunction

function void set_configuration(i2cmb_env_configuration cfg);
  configuration = cfg;
endfunction

function void set_scoreboard(i2cmb_scoreboard sb);
  scoreboard_inst = sb;
endfunction

// -----------------------------------------------------------------------
// Helper: write WB register; if writing CMDR wait for interrupt then
//         read-back CMDR to clear the interrupt flag.
// -----------------------------------------------------------------------
task wb_cmd(bit [1:0] addr, bit [7:0] data);
  wb_transaction wr_trans;
  wb_transaction rd_clr;
  wr_trans      = new("wb_wr");
  wr_trans.addr = addr;
  wr_trans.data = data;
  wr_trans.op   = wb_transaction::WRITE;
  wb_agent_inst.bl_put(wr_trans);

  if (addr == 2'h2) begin
    wb_agent_inst.configuration.bus.wait_for_interrupt();
    rd_clr      = new("wb_rd_clr");
    rd_clr.addr = 2'h2;
    rd_clr.op   = wb_transaction::READ;
    wb_agent_inst.bl_put(rd_clr);
  end
endtask

// -----------------------------------------------------------------------
// Helper: raw WB write with NO interrupt wait (used for commands that
//         do not generate a DON/interrupt, e.g. mcmd_wait=0 or FSMR
//         write-attempt for fsmr_ro_cp).
// -----------------------------------------------------------------------
task direct_wb_write(bit [1:0] addr, bit [7:0] data);
  wb_transaction wr_trans;
  wr_trans      = new("direct_wr");
  wr_trans.addr = addr;
  wr_trans.data = data;
  wr_trans.op   = wb_transaction::WRITE;
  wb_agent_inst.bl_put(wr_trans);
endtask

// -----------------------------------------------------------------------
// Helper: raw WB read (no interrupt wait).
// -----------------------------------------------------------------------
task direct_wb_read(bit [1:0] addr);
  wb_transaction rd_trans;
  rd_trans      = new("direct_rd");
  rd_trans.addr = addr;
  rd_trans.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_trans);
endtask

// -----------------------------------------------------------------------
// I2C write: Start, addr+W, data, Stop
// -----------------------------------------------------------------------
/*task i2c_write(bit [6:0] slv_addr, bit [7:0] data);
  wb_cmd(2'h2, 8'h04);
  wb_cmd(2'h1, {slv_addr, 1'b0});
  wb_cmd(2'h2, 8'h01);
  wb_cmd(2'h1, data);
  wb_cmd(2'h2, 8'h01);
  wb_cmd(2'h2, 8'h05);
endtask */
task i2c_write(bit [6:0] slv_addr, bit [7:0] data, bit force_nack = 0);
  wb_cmd(2'h2, 8'h04); // START
  wb_cmd(2'h1, {slv_addr, 1'b0}); // addr + W


  if (force_nack) begin
    wb_cmd(2'h2, 8'h01); 
    return;              
  end

  wb_cmd(2'h2, 8'h01); 
  wb_cmd(2'h1, data);  
  wb_cmd(2'h2, 8'h01); 
  wb_cmd(2'h2, 8'h05); 
endtask


// -----------------------------------------------------------------------
// I2C read 
// -----------------------------------------------------------------------
task i2c_read(bit [6:0] slv_addr);
  wb_transaction rd_dpr;
  wb_cmd(2'h2, 8'h04);
  wb_cmd(2'h1, {slv_addr, 1'b1});
  wb_cmd(2'h2, 8'h01);
  wb_cmd(2'h2, 8'h03);
  rd_dpr      = new("wb_rd_dpr");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h05);
endtask

// -----------------------------------------------------------------------
// I2C read with ACK then NAK (2-byte read)
// -----------------------------------------------------------------------
task i2c_read_ack_nak(bit [6:0] slv_addr);
  wb_transaction rd_dpr;
  wb_cmd(2'h2, 8'h04);             
  wb_cmd(2'h1, {slv_addr, 1'b1}); 
  wb_cmd(2'h2, 8'h01);             
  wb_cmd(2'h2, 8'h02);             
  rd_dpr      = new("wb_rd_byte1");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h05);             
endtask

// -----------------------------------------------------------------------
// I2C repeated-start sequence
// -----------------------------------------------------------------------
task i2c_write_repstart_read(bit [6:0] slv_addr, bit [7:0] data);
  wb_transaction rd_dpr;
  // Write phase
  wb_cmd(2'h2, 8'h04);             
  wb_cmd(2'h1, {slv_addr, 1'b0}); 
  wb_cmd(2'h2, 8'h01);             
  wb_cmd(2'h1, data);             
  wb_cmd(2'h2, 8'h01);             
  // Repeated start (no Stop)
  wb_cmd(2'h2, 8'h04);            
  // Read phase
  wb_cmd(2'h1, {slv_addr, 1'b1}); 
  wb_cmd(2'h2, 8'h01);             
  wb_cmd(2'h2, 8'h03);             
  rd_dpr      = new("wb_rd_repstart");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h05);                            
endtask

// -----------------------------------------------------------------------
// I2C read-ACK -> repeated start (covers 2->4)
// -----------------------------------------------------------------------
task i2c_readack_repstart_read(bit [6:0] slv_addr);
  wb_transaction rd_dpr;
  wb_cmd(2'h2, 8'h04);
  wb_cmd(2'h1, {slv_addr, 1'b1});
  wb_cmd(2'h2, 8'h01);             // write addr: 4->1
  wb_cmd(2'h2, 8'h02);             // read ACK:   1->2 
  rd_dpr      = new("wb_rd_ack_rs");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h04);             // repeated start: 2->4 
  // Second read
  wb_cmd(2'h1, {slv_addr, 1'b1});
  wb_cmd(2'h2, 8'h01);             // write addr: 4->1
  wb_cmd(2'h2, 8'h03);             // read NAK:   1->3
  rd_dpr      = new("wb_rd_nak_rs");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h05);             // stop: 3->5 
endtask

// -----------------------------------------------------------------------
// I2C read-NAK -> repeated start (covers 3->4)
// -----------------------------------------------------------------------
task i2c_readnak_repstart_read(bit [6:0] slv_addr);
  wb_transaction rd_dpr;
  wb_cmd(2'h2, 8'h04);
  wb_cmd(2'h1, {slv_addr, 1'b1});
  wb_cmd(2'h2, 8'h01);             // write addr: 4->1
  wb_cmd(2'h2, 8'h03);             // read NAK:   1->3 
  rd_dpr      = new("wb_rd_nak_rs2");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h04);             // repeated start: 3->4)
  // Second read
  wb_cmd(2'h1, {slv_addr, 1'b1});
  wb_cmd(2'h2, 8'h01);
  wb_cmd(2'h2, 8'h03);
  rd_dpr      = new("wb_rd_final_nak");
  rd_dpr.addr = 2'h1;
  rd_dpr.op   = wb_transaction::READ;
  wb_agent_inst.bl_put(rd_dpr);
  wb_cmd(2'h2, 8'h05);             // stop: 3->5
endtask

// =======================================================================
// TEST IMPLEMENTATIONS
// =======================================================================

task run_test_main();
  fork
    begin
      i2c_transaction i2c_trans;
      i2c_transaction exp_trans;

      // 32 reads: slave returns 100..131
      for (int i = 0; i < 32; i++) begin
        i2c_trans         = new("i2c_trans");
        i2c_trans.op      = 1;
        i2c_trans.addr    = 7'h22;
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = 8'(100 + i);
        i2c_agent_inst.bl_put(i2c_trans);

        exp_trans         = new("exp_read");
        exp_trans.op      = 1;
        exp_trans.addr    = 7'h22;
        exp_trans.data    = new[1];
        exp_trans.data[0] = 8'(100 + i);
        if (scoreboard_inst != null)
          scoreboard_inst.put_expected_read(exp_trans);
      end

      // 64 reads: slave returns 63..0
      for (int i = 0; i < 64; i++) begin
        i2c_trans         = new("i2c_trans");
        i2c_trans.op      = 1;
        i2c_trans.addr    = 7'h22;
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = 8'(63 - i);
        i2c_agent_inst.bl_put(i2c_trans);

        exp_trans         = new("exp_read");
        exp_trans.op      = 1;
        exp_trans.addr    = 7'h22;
        exp_trans.data    = new[1];
        exp_trans.data[0] = 8'(63 - i);
        if (scoreboard_inst != null)
          scoreboard_inst.put_expected_read(exp_trans);
      end
    end

    // Thread 2: WB master
    begin
      bit [6:0] SLAVE_ADDR = 7'h22;
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      for (int i = 0; i < 32; i++)
        i2c_write(SLAVE_ADDR, 8'(i));

      for (int i = 0; i < 32; i++)
        i2c_read(SLAVE_ADDR);

      for (int i = 0; i < 64; i++) begin
        i2c_write(SLAVE_ADDR, 8'(64 + i));
        i2c_read(SLAVE_ADDR);
      end
    end
  join
endtask


task run_test_directed_reg();
  fork
    // Thread 1: I2C slave 
    begin
      i2c_transaction i2c_trans;
      
      for (int i = 0; i < 3; i++) begin
        i2c_trans      = new("i2c_trans_reg_wr");
        i2c_trans.op   = 0; // 0 = WRITE
        i2c_trans.addr = 7'h22;
        i2c_agent_inst.bl_put(i2c_trans);
      end
     
      for (int i = 0; i < 2; i++) begin
        i2c_trans         = new("i2c_trans_reg_rd");
        i2c_trans.op      = 1; // 1 = READ
        i2c_trans.addr    = 7'h22;
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = 8'(i + 10);
        i2c_agent_inst.bl_put(i2c_trans);
      end
    end

    // Thread 2: WB master
    begin
      bit [6:0] SLAVE_ADDR = 7'h22;
      wb_agent_inst.configuration.bus.wait_for_reset();

      direct_wb_read(2'h0); // CSR Default
      direct_wb_read(2'h1); // DPR Default
      direct_wb_read(2'h2); // CMDR Default
      direct_wb_read(2'h3); // FSMR Default

      begin
        bit [7:0] csr_vals[4] = '{8'h00, 8'h40, 8'h80, 8'hC0};
        bit [7:0] dpr_vals[4] = '{8'h00, 8'hFF, 8'hAA, 8'h55};

        for (int c = 0; c < 4; c++) begin
          wb_cmd(2'h0, csr_vals[c]); // Write CSR state
          direct_wb_read(2'h0);      
          
          for (int d = 0; d < 4; d++) begin
            wb_cmd(2'h1, dpr_vals[d]); // Write DPR data
            direct_wb_read(2'h1);      
          end
        end
      end

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      //wb_cmd(2'h2, 8'h06); 

      direct_wb_write(2'h3, 8'hFF); 
      direct_wb_read(2'h3);   

		//direct_wb_write(2'h2, 8'h10);

      // ==========================================
      // Finish the basic transaction
      // ==========================================
      wb_cmd(2'h1, {SLAVE_ADDR, 1'b0}); // DPR = addr+W
      wb_cmd(2'h2, 8'h04);              // START
      
      wb_cmd(2'h2, 8'h01);              // write addr
      wb_cmd(2'h1, 8'hAA);              // DPR = data
      wb_cmd(2'h2, 8'h01);              // write data
      wb_cmd(2'h2, 8'h05);              // stop
      
      i2c_write(SLAVE_ADDR, 8'h55);
      i2c_write(SLAVE_ADDR, 8'hAA);
      
      i2c_read(SLAVE_ADDR);
      i2c_read(SLAVE_ADDR);
    end
  join
endtask


// -----------------------------------------------------------------------
// test_directed_repstart

task run_test_directed_repstart();
  fork
    
    begin
      i2c_transaction i2c_trans;
      for (int i = 0; i < 10; i++) begin
        i2c_trans         = new("i2c_rpt");
        i2c_trans.op      = 1;
        i2c_trans.addr    = 7'h33;
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = 8'(8'hC0 + i);
        i2c_agent_inst.bl_put(i2c_trans);
      end
    end

    // Thread 2: WB master
    begin
      bit [6:0] SLAVE_ADDR = 7'h33;
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      // write -> repeated start -> read  (covers 1->4)
      i2c_write_repstart_read(SLAVE_ADDR, 8'hDE);

      // read_ack -> repeated start -> read  (covers 1->2, 2->4, 3->5)
      i2c_readack_repstart_read(SLAVE_ADDR);

      // read_nak -> repeated start -> read  (covers 3->4)
      i2c_readnak_repstart_read(SLAVE_ADDR);
    end
  join
endtask

// -----------------------------------------------------------------------
// test_directed_sweep

task run_test_directed_sweep();
  fork
    // Thread 1: I2C slave — queue 128 read responses
    begin
      i2c_transaction i2c_trans;
      for (int addr = 0; addr < 128; addr++) begin
        i2c_trans         = new("i2c_sweep_rd");
        i2c_trans.op      = 1;
        i2c_trans.addr    = 7'(addr);
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = 8'(128 + addr);  // slave returns 128..255
        i2c_agent_inst.bl_put(i2c_trans);
      end
    end

    // Thread 2: WB master — sweep all addresses
    begin
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      // 128 writes: data 0..127, addresses 0..127
      for (int addr = 0; addr < 128; addr++)
        i2c_write(7'(addr), 8'(addr));

      // 128 reads: addresses 0..127, slave returns 128..255
      for (int addr = 0; addr < 128; addr++)
        i2c_read(7'(addr));
    end
  join
endtask

// -----------------------------------------------------------------------
// test_randomt.
// -----------------------------------------------------------------------
task run_test_random();
  int unsigned num_writes;
  int unsigned num_reads;
  bit [6:0]    rand_addr;
  bit [7:0]    rand_data;

  num_writes = $urandom_range(32, 64);
  num_reads  = $urandom_range(32, 64);

  fork
    begin
      i2c_transaction i2c_trans;
      for (int i = 0; i < num_reads; i++) begin
        i2c_trans         = new("i2c_rand");
        i2c_trans.op      = 1;
        rand_addr         = $urandom_range(0, 127);
        i2c_trans.addr    = rand_addr;
        i2c_trans.data    = new[1];
        i2c_trans.data[0] = $urandom_range(0, 255);
        i2c_agent_inst.bl_put(i2c_trans);
      end
    end

    // Thread 2: WB master — random writes then reads
    begin
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      for (int i = 0; i < num_writes; i++) begin
        rand_addr = $urandom_range(0, 127);
        rand_data = $urandom_range(0, 255);
        i2c_write(rand_addr, rand_data);
      end

      for (int i = 0; i < num_reads; i++) begin
        rand_addr = $urandom_range(0, 127);
        i2c_read(rand_addr);
      end
    end
  join
endtask

task run_test_error_nack();
  fork

    begin

    end

    // Thread 2: WB master
    begin
      bit [6:0] SLAVE_ADDR = 7'h55;
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      // Try write without slave response → NACK
      i2c_write(SLAVE_ADDR, 8'hAA, 1);

      // Try read without slave response → NACK
      i2c_read(SLAVE_ADDR);
	  
	  // Normal write (ACK)
	  i2c_write(SLAVE_ADDR, 8'hBB, 0);
	  
	  // Forced NACK write
	  i2c_write(SLAVE_ADDR, 8'hCC, 1);
    end
  join
endtask

task run_test_error_flag();
  fork
    begin
      // No slave → force error
    end

    begin
      bit [6:0] SLAVE_ADDR = 7'h66;
      wb_agent_inst.configuration.bus.wait_for_reset();

      wb_cmd(2'h0, 8'hC0);
      wb_cmd(2'h1, 8'h00);
      wb_cmd(2'h2, 8'h06);

      // Multiple failed ops → triggers error_flag
      repeat (5) begin
        i2c_write(SLAVE_ADDR, $urandom);
      end
    end
  join
endtask

// =======================================================================
// run() — dispatches to the selected test via +TEST_NAME plusarg
// =======================================================================
virtual task run();
  string test_name;

  if (!$value$plusargs("TEST_NAME=%s", test_name))
    test_name = "test_main";

  $display("[GEN] Running test: %s", test_name);

  case (test_name)
    "test_main"             : run_test_main();
    "test_directed_reg"     : run_test_directed_reg();
    "test_directed_sweep"   : run_test_directed_sweep();
    "test_directed_repstart": run_test_directed_repstart();
    "test_random"           : run_test_random();
	"test_error_nack": run_test_error_nack();
    default: begin
      $display("[GEN] WARNING: unknown TEST_NAME='%s', running test_main", test_name);
      run_test_main();
    end
  endcase
endtask

endclass
