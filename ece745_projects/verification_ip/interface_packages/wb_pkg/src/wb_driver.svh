class wb_driver extends ncsu_component #(wb_transaction);

wb_configuration configuration;
virtual wb_if    bus;

function new(string name="", ncsu_component_base parent=null); 
	super.new(name, parent);
endfunction

//Just to save the configuration
function void set_configuration(wb_configuration cfg);
	configuration = cfg;
endfunction

virtual function void build();
	super.build();
	bus = configuration.bus;
endfunction

// if WRITE - it calls master_write on the interface
// if READ - it calls master_read and puts data back into the transaction
virtual task bl_put(input wb_transaction trans);
	if (trans.op == wb_transaction::WRITE) begin
		bus.master_write(trans.addr, trans.data);
	end else begin
		bus.master_read(trans.addr, trans.data);
	end
endtask

endclass
