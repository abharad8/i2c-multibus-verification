class wb_monitor extends ncsu_component #(wb_transaction);

wb_configuration configuration;
virtual wb_if    bus;
ncsu_component #(wb_transaction) agent;

function new(string name="", ncsu_component_base parent=null); 
	super.new(name, parent);
endfunction

//Saving the configuration
function void set_configuration(wb_configuration cfg);
	configuration = cfg;
endfunction

function void set_agent(ncsu_component #(wb_transaction) agt);
	agent = agt;
endfunction

//virtual interface from config
virtual function void build();
	super.build();
	bus = configuration.bus;
endfunction

//Always monitors the transactions
virtual task run();
	forever begin
		wb_transaction trans;
		bit [1:0] addr;
		bit [7:0] data;
		bit       we;
		
		bus.master_monitor(addr, data, we);
		
		trans = new("wb_trans");
		trans.addr = addr;
		trans.data = data;
		trans.op   = we ? wb_transaction::WRITE : wb_transaction::READ;
//Send the captured data to the agent - which sends it to the scoreboard
		agent.nb_put(trans);
	end
endtask
endclass
