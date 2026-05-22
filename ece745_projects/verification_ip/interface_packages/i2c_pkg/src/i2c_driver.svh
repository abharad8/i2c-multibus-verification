class i2c_driver extends ncsu_component #(i2c_transaction);

  i2c_configuration configuration;
  virtual i2c_if    bus;
  ncsu_component #(i2c_transaction) agent;

  function new(string name="", ncsu_component_base parent=null); 
    super.new(name, parent);
  endfunction

  function void set_configuration(i2c_configuration cfg);
    configuration = cfg;
  endfunction
  
  //to tell the DUT about what to return in case of raed
  function void set_agent(ncsu_component #(i2c_transaction) agt);
    agent = agt;
  endfunction

  virtual function void build();
    super.build();
    bus = configuration.bus;
  endfunction

// Wait for data to be sent by the DUT
  virtual task run();
    forever begin
		i2c_transaction trans;
		bit [7:0] write_data [];
		bit transfer_complete;
      
		trans = new("i2c_trans"); 

		//Wait for the DUT to initiate a transfer
		bus.wait_for_i2c_transfer(trans.op, write_data);

		//If READ operation, need to provide data
		if (trans.op == 1'b1) begin

			agent.bl_get(trans); 
			bus.provide_read_data(trans.data, transfer_complete);
      end
    end
  endtask

endclass
