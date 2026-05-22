class i2c_agent extends ncsu_component #(i2c_transaction);

i2c_configuration configuration;
i2c_driver        driver;
i2c_monitor       monitor;
mailbox #(i2c_transaction) response_mbox;

// Wired to i2cmb_scoreboard in the environment
ncsu_component #(i2c_transaction) subscriber;

function new(string name="", ncsu_component_base parent=null); 
	super.new(name, parent);
	response_mbox = new();
endfunction

//save config and then send to driver and monitor
function void set_configuration(i2c_configuration cfg);
	configuration = cfg;
endfunction

//decides that the scoreboiard is the final destination
function void set_subscriber(ncsu_component #(i2c_transaction) sub);
	subscriber = sub;
endfunction

//To create a driver and monitor and connect them
virtual function void build();
	super.build();
	
	driver = new("driver", this);
	driver.set_configuration(configuration);
	driver.set_agent(this);
	driver.build();
	
	monitor = new("monitor", this);
	monitor.set_configuration(configuration);
	monitor.set_agent(this);
	monitor.build();
endfunction

// Generator queues a read-response here
virtual task bl_put(input i2c_transaction trans);
	response_mbox.put(trans);
endtask

// Driver calls this to fetch the next read-response from the mailbox
virtual task bl_get(output i2c_transaction trans);
	response_mbox.get(trans);
endtask

// Monitor forward observed transaction to scoreboard
virtual function void nb_put(input i2c_transaction trans);
	if (subscriber != null) subscriber.nb_put(trans);
endfunction

virtual task run();
	fork
		monitor.run();
		driver.run();
	join_none
endtask

endclass
