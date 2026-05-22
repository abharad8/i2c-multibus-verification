interface i2c_if #(
    int I2C_ADDR_WIDTH = 7,
    int I2C_DATA_WIDTH = 8
)(
	inout scl,
	inout sda 
);

	// Internal logic signals for tasks to use
    logic scl_o = 1'b1;
    logic sda_o = 1'b1;
    wire  scl_i = scl;
    wire  sda_i = sda;

    // Open-drain 
    assign scl = (scl_o == 1'b0) ? 1'b0 : 1'bz;
    assign sda = (sda_o == 1'b0) ? 1'b0 : 1'bz;


	
	initial reset_bus();
	//Initial task
    task reset_bus();
        scl_o = 1'b1; 
        sda_o = 1'b1;
    endtask
	
	


    // TASK 1: wait_for_i2c_transfer, Detect when the Master starts talking and collect written data.
    task wait_for_i2c_transfer (
        output bit op, 
        output bit [I2C_DATA_WIDTH-1:0] write_data []
    );
	bit[7:0]bit_stream;
	bit stop_flag;
	
	@(negedge sda_i iff (scl_i == 1'b1));
	//$display("I2C_IF: Start condition detected");
	
	for (int i=0; i<I2C_ADDR_WIDTH; i++)
	begin
		@(posedge scl_i);
		bit_stream[(I2C_ADDR_WIDTH - 1)-i] = sda_i;
	end
	
	@(posedge scl_i);
	op = sda_i;
	
	@(negedge scl_i); 
	sda_o = 1'b0;
	
	@(posedge scl_i);
	
	@(negedge scl_i);
	sda_o = 1'b1;
	
	if (op == 1'b0)
	begin
		write_data = new[0];
		while (!stop_flag) 
		begin
			fork
				begin:get_data
				for (int i=0; i<I2C_DATA_WIDTH; i++)
				begin
					@(posedge scl_i);
					bit_stream[(I2C_DATA_WIDTH-1)-i] = sda_i;
				end
				
				write_data = new[write_data.size() + 1](write_data);
				write_data[write_data.size() - 1] = bit_stream;
				//$display("Byte received: %h", bit_stream);
				
					@(negedge scl_i);
					sda_o = 1'b0;
					
					@(posedge scl_i);
					
					@(negedge scl_i);
					sda_o = 1'b1;
				end

				begin:stop_detectiom
				@(posedge sda_i iff (scl_i == 1'b1));
				stop_flag = 1;
				end
			join_any
			disable fork;
			
			if(stop_flag) 
			begin 
			//$display("Stop command detected");
			break;
			end
		end
	end
		
    endtask


    // TASK 2: provide_read_data, When the Master wants to read, the Slave must drive the SDA line.
    task provide_read_data (
        input bit [I2C_DATA_WIDTH-1:0] read_data [], 
        output bit transfer_complete
    );
	automatic int i = 0;
	automatic bit nack_received = 0;
	transfer_complete = 0;
	
	while (i < read_data.size() && !nack_received) 
	begin
		for(int bit_index = 0; bit_index < I2C_DATA_WIDTH; bit_index++) 
		begin
			if (i != 0 || bit_index != 0)@(negedge scl_i);   
			sda_o = read_data[i][(I2C_DATA_WIDTH-1)-bit_index];//check if this will work
		end
		
		@(negedge scl_i);
		
		sda_o = 1'b1;
		
		@(posedge scl_i);
		
		if(sda_i == 1'b1) 
		begin
			nack_received = 1;
			//$display("Master sent NACK. Ending Transfer at byte index %0d.", i);
		end
		else 
		begin
			//$display("Master sent ACK. Preparing next byte");
			i++;
		end
	
	end
	
	@(posedge sda_i iff scl_i === 1'b1);
	transfer_complete = 1;
	//$display("Read data transfer complete");

	sda_o = 1'b1;
	
    endtask

    // TASK 3: monitor, Watch the bus passively and record everything that happens.
    task monitor (
        output bit [I2C_ADDR_WIDTH-1:0] addr, 
        output bit op, 
        output bit [I2C_DATA_WIDTH-1:0] data []
    );
	bit [I2C_DATA_WIDTH-1:0] temp_byte;
	automatic bit stop_flag = 0;
	
	data = new[0];
	
	@(negedge sda_i iff (scl_i == 1'b1));
	//$display("Monitor start condition detected");
	
	for (int i=0; i < I2C_ADDR_WIDTH; i++) begin
		@(posedge scl_i);
		addr[(I2C_ADDR_WIDTH-1) -i] = sda_i;
	end
	
	@(posedge scl_i);
	op = sda_i;
	@(posedge scl_i);
	
	while(!stop_flag) 
	begin
		fork
		begin: capture_byte
			for (int j=0; j< I2C_DATA_WIDTH; j++) 
			begin
				@(posedge scl_i);
				temp_byte[(I2C_DATA_WIDTH-1)-j] = sda_i;
			end

			@(posedge scl_i)
			
			data = new[data.size() + 1](data);
			data[data.size()-1] = temp_byte;
			//$display("Captured byte: %h", temp_byte);
		
		end
		
		begin: capture_stop
			@(posedge sda_i iff (scl_i == 1'b1));
			stop_flag = 1;
		end
		join_any
		disable fork;
		if(stop_flag) break;
	end
	
	//$display("Stop detected, monitoring stopped");
	
    endtask

endinterface


