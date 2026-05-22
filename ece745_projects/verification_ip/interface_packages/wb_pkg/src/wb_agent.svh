class wb_agent extends ncsu_component #(wb_transaction);

wb_configuration configuration;
wb_driver        driver;
wb_monitor       monitor;

// Wired to i2cmb_predictor in the environment
ncsu_component #(wb_transaction) subscriber;

function new(string name="", ncsu_component_base parent=null); 
  super.new(name, parent);
endfunction

//Saving the configuration
function void set_configuration(wb_configuration cfg);
  configuration = cfg;
endfunction

//connect the agent to the predictor
function void set_subscriber(ncsu_component #(wb_transaction) sub);
  subscriber = sub;
endfunction

//Connecting driver and monitor
virtual function void build();
  super.build();
  driver = new("driver", this);
  driver.set_configuration(configuration);
  driver.build();

  monitor = new("monitor", this);
  monitor.set_configuration(configuration);
  monitor.set_agent(this);
  monitor.build();
endfunction

virtual task bl_put(input wb_transaction trans);
  driver.bl_put(trans);
endtask

//Overrides base-class no-op forwards to predictor
virtual function void nb_put(input wb_transaction trans);
  if (subscriber != null) subscriber.nb_put(trans);
endfunction

virtual task run();
  fork monitor.run(); join_none
endtask

endclass
