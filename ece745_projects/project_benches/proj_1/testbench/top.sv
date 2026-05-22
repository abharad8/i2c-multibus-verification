`timescale 1ns / 10ps

module top();

parameter int WB_ADDR_WIDTH = 2;
parameter int WB_DATA_WIDTH = 8;
parameter int NUM_I2C_BUSSES = 1;

//Newly added
parameter bit[6:0] I2C_SLAVE_ADDR = 7'h22;

bit  clk;
bit  rst = 1'b1;
wire cyc;
wire stb;
wire we;
tri1 ack;
wire [WB_ADDR_WIDTH-1:0] adr;
wire [WB_DATA_WIDTH-1:0] dat_wr_o;
wire [WB_DATA_WIDTH-1:0] dat_rd_i;
wire irq;
tri  [NUM_I2C_BUSSES-1:0] scl;
tri  [NUM_I2C_BUSSES-1:0] sda;

pullup(scl[0]);
pullup(sda[0]);

// ****************************************************************************
// Clock generator
initial begin: clk_gen
        clk = 0;
        forever #5 clk = ~clk;

end

// ****************************************************************************
// Reset generator
initial begin: rst_gen
        rst = 1'b1;
        #113 rst = 1'b0;

end

// ****************************************************************************
// Monitor Wishbone bus and display transfers in the transcript

initial begin: wb_monitoring
    logic [WB_ADDR_WIDTH-1:0] mon_addr;
    logic [WB_DATA_WIDTH-1:0] mon_data;
    logic                     mon_we;

	wait(rst == 1'b0);
	forever begin
        wb_bus.master_monitor(mon_addr, mon_data, mon_we); 
        
        //$display("WB_MONITOR: Observed Transfer | Addr: 0x%h | Data: 0x%h | WE: %b @ %t", 
         //       mon_addr, mon_data, mon_we, $time);

	end
end 

//*****************************************************************************
//New Initial block for I@C_IF
initial begin : monitor_i2c_bus
    
    bit [6:0] observed_addr;
    bit       observed_op;
    bit [7:0] observed_data [];
	
	wait(rst == 1'b0);

    forever begin
        
        i2c_bus.monitor(observed_addr, observed_op, observed_data);
        if (observed_op == 1'b0) 
            $display("I2C_BUS WRITE Transfer: Addr 0x%h, Data %p\t\t Time:%t", observed_addr, observed_data, $time);
        else 
            $display("I2C_BUS READ   Transfer: Addr 0x%h, Data %p\t\t Time:%t", observed_addr, observed_data, $time);
        $display("---------------------------------------");
    end
end

// ****************************************************************************
// Define the flow of the simulation
/*initial begin: test_flow
    // Variable to capture read-back data if needed
    logic [WB_DATA_WIDTH-1:0] read_data;

    $display("TEST_FLOW: Simulation Start."); bjwhdbkjwj

    // Synchronize with Reset
    @(negedge rst);
    repeat(10) @(posedge clk);
    $display("TEST_FLOW: Reset released. Starting Example 1.");

    // 6.1 Example 1: Enable the IICMB core

    wb_bus.master_write(2'h0, 8'hC0); 
    $display("TEST_FLOW: Example 1 (Enable Core) written to CSR.");

    // 6.3 Example 3: Write 0x78 to slave 0x22 on I2C bus #5

    $display("TEST_FLOW: Starting Example 3 sequence...");

    wb_bus.master_write(2'h1, 8'h05);

    wb_bus.master_write(2'h2, 8'h06);
    
    // 3. Wait for DON bit or interrupt
	do begin
		wb_bus.master_read(2'h2, read_data); // Read CMDR
	end while (read_data[7] == 1'b0);        // Loop while DON is 0
    
    wb_bus.master_write(2'h2, 8'h04);
    
    // 5. Wait for DON/IRQ
	do begin
        wb_bus.master_read(2'h2, read_data);
    end while (read_data[7] == 1'b0);
    
    wb_bus.master_write(2'h1, 8'h44);
    
    wb_bus.master_write(2'h2, 8'h01);
    
    // 8. Wait for DON/IRQ
	do begin
        wb_bus.master_read(2'h2, read_data);
    end while (read_data[7] == 1'b0);

    wb_bus.master_write(2'h1, 8'h78);

    wb_bus.master_write(2'h2, 8'h01);
    
    // 11. Wait for DON/IRQ
	do begin
        wb_bus.master_read(2'h2, read_data);
    end while (read_data[7] == 1'b0);

    wb_bus.master_write(2'h2, 8'h05);
    
    // 13. Wait for DON/IRQ
	do begin
        wb_bus.master_read(2'h2, read_data);
    end while (read_data[7] == 1'b0);

    $display("TEST_FLOW: Example 3 Sequence Completed successfully.");

    #1000ns;
    $display("TEST_FLOW: Simulation Finished.");
    $finish;
end 
*/

// ****************************************************************************
// Define the flow of the simulation
// ****************************************************************************
initial begin: test_flow
    localparam bit [6:0] SLAVE_ADDR = 7'h22;


    @(negedge rst);
    repeat(10) @(posedge clk);

    wb_bus.master_write(2'h0, 8'hC0);
	wb_cmd(2'h1, 8'h00);   
	wb_cmd(2'h2, 8'h06);
	
	$display("=============== 32 WRITES ===============");
    //Write values 0..31 to the I2C slave
    for (int i = 0; i < 32; i++)
        i2c_write(SLAVE_ADDR, 8'(i));
		
	repeat(10) @(posedge clk);
		
	$display("=============== 32 READS ===============");
	//Read values:
	begin
		bit [7:0] rxdata;
		for (int i = 0; i < 32; i++)
		begin
			i2c_read(SLAVE_ADDR, rxdata);
		end
		wb_cmd(2'h2, 8'h03); 	
	end
	            
	
	// 64 alternating write/read transfers
	// Writes: data 64..127, Reads: slave returns 63..0
	$display("======= ALTERNATING 64 WRITES & WRITES=======");
	begin
		logic [7:0] rxdata;
		for (int i = 0; i < 64; i++) begin
			i2c_write(SLAVE_ADDR, 8'(64 + i));   // write 64..127
			i2c_read(SLAVE_ADDR, rxdata);          // read, slave returns 63..0
		end
	end

    #1000ns;
    $display("TEST_FLOW: Simulation Finished.");
    $finish;
    #1000ns;
    $display("TEST_FLOW: Simulation Finished.");
    $finish;
end


// ****************************************************************************
// Instantiate the Wishbone master Bus Functional Model
wb_if       #(
      .ADDR_WIDTH(WB_ADDR_WIDTH),
      .DATA_WIDTH(WB_DATA_WIDTH)
      )
wb_bus (
  // System sigals
  .clk_i(clk),
  .rst_i(rst),
  // Master signals
  .cyc_o(cyc),
  .stb_o(stb),
  .ack_i(ack),
  .adr_o(adr),
  .we_o(we),
  // Slave signals
  .cyc_i(),
  .stb_i(),
  .ack_o(),
  .adr_i(),
  .we_i(),
  // Shred signals
  .dat_o(dat_wr_o),
  .dat_i(dat_rd_i)
  );
  
//*****************************************************************************
//Instantiate the I2C Model
i2c_if #(
    .I2C_ADDR_WIDTH(7),
    .I2C_DATA_WIDTH(8)
)
i2c_bus(
    .scl(scl[0]), 
    .sda(sda[0])
);

// ****************************************************************************
// Instantiate the DUT - I2C Multi-Bus Controller
\work.iicmb_m_wb(str) #(.g_bus_num(NUM_I2C_BUSSES)) DUT
  (
    // ------------------------------------
    // -- Wishbone signals:
    .clk_i(clk),         // in    std_logic;                            -- Clock
    .rst_i(rst),         // in    std_logic;                            -- Synchronous reset (active high)
    // -------------
    .cyc_i(cyc),         // in    std_logic;                            -- Valid bus cycle indication
    .stb_i(stb),         // in    std_logic;                            -- Slave selection
    .ack_o(ack),         //   out std_logic;                            -- Acknowledge output
    .adr_i(adr),         // in    std_logic_vector(1 downto 0);         -- Low bits of Wishbone address
    .we_i(we),           // in    std_logic;                            -- Write enable
    .dat_i(dat_wr_o),    // in    std_logic_vector(7 downto 0);         -- Data input
    .dat_o(dat_rd_i),    //   out std_logic_vector(7 downto 0);         -- Data output
    // ------------------------------------
    // ------------------------------------
    // -- Interrupt request:
    .irq(irq),           //   out std_logic;                            -- Interrupt request
    // ------------------------------------
    // ------------------------------------
    // -- I2C interfaces:
    .scl_i(scl),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Clock inputs
    .sda_i(sda),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Data inputs
    .scl_o(scl),         //   out std_logic_vector(0 to g_bus_num - 1); -- I2C Clock outputs
    .sda_o(sda)          //   out std_logic_vector(0 to g_bus_num - 1)  -- I2C Data outputs
    // ------------------------------------
  );


// ****************************************************************************
// Helper task: write to a WB register; if writing CMDR, poll until DON=1
// ****************************************************************************
task wb_cmd(input bit [1:0] addr, input bit [7:0] data);
    logic [7:0] cmdr;
    wb_bus.master_write(addr, data);
    
    if (addr != 2'h2) return;

    do begin
        wb_bus.master_read(2'h2, cmdr);
    end while (cmdr[7:4] == 4'b0);
endtask

// Helper: full I2C write through DUT
task i2c_write(input bit [6:0] slv_addr, input bit [7:0] data);
    
    wb_cmd(2'h2, 8'h04);             // CMDR = Start
    wb_cmd(2'h1, {slv_addr, 1'b0}); // DPR = addr + W
    wb_cmd(2'h2, 8'h01);             // CMDR = Write
    wb_cmd(2'h1, data);              // DPR = data byte
    wb_cmd(2'h2, 8'h01);             // CMDR = Write
    wb_cmd(2'h2, 8'h05);             // CMDR = Stop
endtask

// Helper: full I2C read through DUT
task i2c_read(input bit [6:0] slv_addr, output bit [7:0] rxdata);
    
    wb_cmd(2'h2, 8'h04);				// CMDR = Start
    wb_cmd(2'h1, {slv_addr, 1'b1}); 	// DPR = addr + R
    wb_cmd(2'h2, 8'h01); 				// CMDR = Write (address phase)
    wb_cmd(2'h2, 8'h02);             	// CMDR = Read w/ NAK

    wb_bus.master_read(2'h1, rxdata);	// get byte from DPR
	
    wb_cmd(2'h2, 8'h05);             	// CMDR = Stop


endtask

// ****************************************************************************
// I2C Slave responder - runs concurrently with test_flow
// ****************************************************************************
initial begin : i2c_slave_response
    bit       op;
    bit [7:0] write_data [];
    bit [7:0] read_data  [];
    bit       transfer_complete;

    wait(rst == 1'b0);

    // 32 writes — slave just ACKs each one
    repeat(32) i2c_bus.wait_for_i2c_transfer(op, write_data);
	
	// 32 reads — slave returns 100..131
	begin
    automatic int r = 0;
    while (r < 32) begin
        bit [7:0] val;
        i2c_bus.wait_for_i2c_transfer(op, write_data);
        if (op == 1'b1) begin
            val = 8'd100 + r[7:0];
            read_data = new[1];
            read_data[0] = val;
            i2c_bus.provide_read_data(read_data, transfer_complete);
            r++;           // only increment when a real READ was served
        end
    end
	end
	
	// 64 alternating write/read — slave ACKs writes, returns 63..0 for reads
	begin
		automatic int r = 0;
		repeat(64) begin
			// absorb the write
			i2c_bus.wait_for_i2c_transfer(op, write_data);
			// respond to the read
			i2c_bus.wait_for_i2c_transfer(op, write_data);
			if (op == 1'b1) begin
				read_data = new[1];
				read_data[0] = 8'(63 - r);
				i2c_bus.provide_read_data(read_data, transfer_complete);
				r++;
			end
		end
	end
end

endmodule







