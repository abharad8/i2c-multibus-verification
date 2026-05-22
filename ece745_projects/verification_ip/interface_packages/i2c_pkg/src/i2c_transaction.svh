class i2c_transaction extends ncsu_transaction;

bit [6:0] addr;
bit       op;       // 0=Write, 1=Read
bit [7:0] data [];  

//Constructor
function new(string name=""); 
    super.new(name);
endfunction

//Helper function to printtransaction in transcript
virtual function string convert2string();
	string str;
	str = $sformatf("Addr: 0x%h, Op: %s, Data: '{", addr, (op ? "READ" : "WRITE"));
	foreach(data[i]) begin
		str = {str, $sformatf("0x%h ", data[i])};
	end
	str = {str, "}"};
	return str;
endfunction

endclass
