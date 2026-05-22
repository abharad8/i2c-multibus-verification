class i2c_monitor extends ncsu_component #(i2c_transaction);

i2c_configuration configuration;
virtual i2c_if    bus;
ncsu_component #(i2c_transaction) agent;

function new(string name="", ncsu_component_base parent=null); 
	super.new(name, parent);
endfunction

function void set_configuration(i2c_configuration cfg);
	configuration = cfg;
endfunction

//agent forwards the transaction into the scoreboard
function void set_agent(ncsu_component #(i2c_transaction) agt);
	agent = agt;
endfunction

virtual function void build();
	super.build();
	bus = configuration.bus;
endfunction

//continuously monitors the i2c bus
virtual task run();
	forever begin
		i2c_transaction trans;
		trans = new("i2c_trans");
	
		bus.monitor(trans.addr, trans.op, trans.data);
	
		// NCSU_HIGH keeps this out of the transcript (verbosity default = NCSU_MEDIUM)
		ncsu_info("I2C_MONITOR", trans.convert2string(), NCSU_HIGH);
	
		if (agent != null) agent.nb_put(trans);
	end
endtask

endclass
