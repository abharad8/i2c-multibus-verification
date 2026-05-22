class i2c_configuration extends ncsu_configuration;

//virtual interface to the physical I2C bus
virtual i2c_if bus;

//Constructor
function new(string name=""); 
	super.new(name);
endfunction

endclass
