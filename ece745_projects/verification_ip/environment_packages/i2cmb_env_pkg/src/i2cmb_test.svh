class i2cmb_test extends ncsu_component;
  i2cmb_env_configuration cfg;
  i2cmb_environment       env;
  i2cmb_generator         gen;


//constructor for all
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
    cfg = new("cfg");
    env = new("env", this);
    gen = new("gen", this);
  endfunction

//Creates all connections between the components of the TB
  virtual function void build();
    env.set_configuration(cfg);
    env.build();
    gen.set_configuration(cfg);
    gen.set_agent(env.wb_agent_inst, env.i2c_agent_inst);
    gen.set_scoreboard(env.scoreboard);
  endfunction

//Running the entire test
  virtual task run();
    env.run();
    gen.run();
    env.scoreboard.report();
  endtask

endclass
