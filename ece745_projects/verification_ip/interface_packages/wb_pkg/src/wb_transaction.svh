class wb_transaction extends ncsu_transaction;
//`ncsu_register_object(wb_transaction)

typedef enum bit {WRITE, READ} op_t;

bit [1:0] addr;
op_t      op;
bit [7:0] data;

//Constructoe
function new(string name=""); 
	super.new(name);
endfunction

//Converts transaction to string to print in transcript
virtual function string convert2string();
	return $sformatf("Addr: 0x%h, Op: %s, Data: 0x%h", addr, op.name(), data);
endfunction

endclass
