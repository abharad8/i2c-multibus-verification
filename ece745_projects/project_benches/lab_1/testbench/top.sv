`timescale 1ns / 10ps

module top();

parameter int WB_ADDR_WIDTH = 2;
parameter int WB_DATA_WIDTH = 8;
parameter int NUM_I2C_BUSSES = 1;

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

    
        wb_bus.master_monitor(mon_addr, mon_data, mon_we); 
        
        $display("WB_MONITOR: Observed Transfer | Addr: 0x%h | Data: 0x%h | WE: %b @ %t", 
                 mon_addr, mon_data, mon_we, $time);
    

end

// ****************************************************************************
// Define the flow of the simulation
initial begin: test_flow
    // Variable to capture read-back data if needed
    logic [WB_DATA_WIDTH-1:0] read_data;

    $display("TEST_FLOW: Simulation Start.");

    // Synchronize with Reset
    @(negedge rst);
    repeat(10) @(posedge clk);
    $display("TEST_FLOW: Reset released. Starting Example 1.");

    // 6.1 Example 1: Enable the IICMB core

    wb_bus.master_write(2'h0, 8'h80); 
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


endmodule
