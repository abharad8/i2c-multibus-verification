class i2cmb_wb_subscriber_mux extends ncsu_component #(.T(wb_transaction));
  ncsu_component #(wb_transaction) sub_a;
  i2cmb_coverage                   cov_h;

  function new(string name = "wb_subscriber_mux", ncsu_component_base parent = null);
    super.new(name, parent);
  endfunction

  virtual function void nb_put(input wb_transaction trans);
    if (sub_a != null)
      sub_a.nb_put(trans);
    if (cov_h != null)
      cov_h.write_wb(trans);
  endfunction
endclass

class i2cmb_i2c_subscriber_mux extends ncsu_component #(.T(i2c_transaction));
  ncsu_component #(i2c_transaction) sub_a;
  ncsu_component #(i2c_transaction) sub_b;

  function new(string name = "i2c_subscriber_mux", ncsu_component_base parent = null);
    super.new(name, parent);
  endfunction

  virtual function void nb_put(input i2c_transaction trans);
    if (sub_a != null)
      sub_a.nb_put(trans);
    if (sub_b != null)
      sub_b.nb_put(trans);
  endfunction
endclass

class i2cmb_environment extends ncsu_component;

  i2cmb_env_configuration cfg;

  wb_agent                wb_agent_inst;
  i2c_agent               i2c_agent_inst;
  i2cmb_predictor         predictor;
  i2cmb_scoreboard        scoreboard;
  i2cmb_coverage          coverage;
  i2cmb_wb_subscriber_mux wb_mux;
  i2cmb_i2c_subscriber_mux i2c_mux;

  function new(string name = "i2cmb_environment", ncsu_component_base parent = null);
    super.new(name, parent);
  endfunction

  function void set_configuration(i2cmb_env_configuration cfg);
    this.cfg = cfg;
  endfunction

  virtual function void build();
    wb_agent_inst = new("wb_agent", this);
    wb_agent_inst.set_configuration(cfg.wb_cfg);
    wb_agent_inst.build();

    i2c_agent_inst = new("i2c_agent", this);
    i2c_agent_inst.set_configuration(cfg.i2c_cfg);
    i2c_agent_inst.build();

    predictor = new("predictor", this);
    scoreboard = new("scoreboard", this);
    predictor.set_scoreboard(scoreboard);

    coverage = new("coverage", this);
    coverage.cfg = cfg;

    wb_mux = new("wb_mux", this);
    wb_mux.sub_a = predictor;
    wb_mux.cov_h = coverage;

    i2c_mux = new("i2c_mux", this);
    i2c_mux.sub_a = scoreboard;
    i2c_mux.sub_b = coverage;

    // Agents, not monitors, own set_subscriber().
    wb_agent_inst.set_subscriber(wb_mux);
    i2c_agent_inst.set_subscriber(i2c_mux);
  endfunction

  virtual task run();
    fork
      wb_agent_inst.run();
      i2c_agent_inst.run();
    join_none
  endtask

endclass