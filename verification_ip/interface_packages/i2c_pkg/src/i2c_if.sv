interface i2c_if #(
    int NUM_I2C_BUSSES = 1,
	int I2C_ADDR_WIDTH = 7,
	int I2C_DATA_WIDTH = 8
	)
(
  input triand [NUM_I2C_BUSSES-1:0] scl,
  input triand [NUM_I2C_BUSSES-1:0] sda,
  output bit [NUM_I2C_BUSSES-1:0] sda_o,
  input wire clock
);

import datatype_pkg::*;

bit [6:0] addr_val = 7'b0100010;
bit [I2C_ADDR_WIDTH:0] addr_data;

bit read_bit;

  task wait_for_i2c_transfer(output i2c_op_t op, 
      output bit [I2C_DATA_WIDTH-1:0] write_data []);

     bit readbit;
     control_op_t op_type;
     bit stop;
     sda_o = 1'b1;
     op_type = ERROR;
     stop = 1'b0;

     while(op_type != START) begin
        read(op_type, readbit);
     end
   

     for(int i = I2C_ADDR_WIDTH-1; i >= 0; i--) begin
        read(op_type, readbit);
        addr_data[i] = readbit;
     end


     read(op_type, readbit);
     if(readbit) op = READ;
     else op = WRITE;
     write_data = new[1];

     if(addr_data == addr_val) begin
        
        sda_o = 1'b0;
        @(posedge scl);
        @(negedge scl);
        sda_o = 1'b1;
        if(op == WRITE) begin
           while(!stop) begin
              for(int i = I2C_DATA_WIDTH-1; i >= 0; i--) begin
                 read(op_type, readbit);
                 if(op_type == STOP) begin
                    stop = 1'b1;
                    break;
                 end
                 write_data[write_data.size()-1][i] = readbit;
              end
              if(!stop) begin
                 sda_o = 1'b0;
                 @(posedge scl);
                 @(negedge scl);
                 sda_o = 1'b1;
                 write_data = new[write_data.size()+1](write_data);
              end
           end
        end
     end

  endtask

  task provide_read_data(input bit [I2C_DATA_WIDTH-1:0] read_data [],
       output bit transfer_complete); 
      control_op_t op;
      bit read_bit;

      for(int i = I2C_DATA_WIDTH-1; i >= 0; i--) begin
         sda_o = read_data[read_data.size()-1][i];
         @(posedge scl);
         @(negedge scl);
      end
      sda_o = 1'b1;
      read(op, read_bit);
      if(!read_bit) begin
         transfer_complete = 1'b0;
      end
      else begin
	 while(op != STOP) begin
            read(op, read_bit);
            if(op == STOP) transfer_complete = 1'b1;
          end
      end
  endtask

  task monitor(output bit [I2C_ADDR_WIDTH-1:0] addr, output i2c_op_t op,
       output bit [I2C_DATA_WIDTH-1:0] data []);

     bit data_read;
     control_op_t data_op;
     bit read_stop;
     
     data_op = ERROR;
     read_stop = 0;

     while(data_op != START) begin
        read(data_op, data_read);       
     end
    
     for(int i = I2C_ADDR_WIDTH-1; i >= 0; i--) begin
        read(data_op, data_read);
        addr[i] = data_read;
     end
     
     read(data_op, data_read);
     if(data_read) op = READ;
     else op = WRITE;
     data = new[1];

     while(!read_stop) begin
        read(data_op, data_read);
        for(int i = I2C_DATA_WIDTH-1; i >= 0; i--) begin
           read(data_op, data_read);
           if(data_op == STOP) begin
              read_stop = 1'b1;
              data = new[data.size()-1] (data);
              break;
           end
           else data[data.size()-1][i] = data_read; 
        end
        if(!read_stop) begin
           data = new[data.size()+1] (data);
        end
     end   
  endtask

  task read(output control_op_t read_op, output bit read_bit);
   fork
      begin : start
         wait(scl); 
         @(negedge sda);
         read_op = START;
      end
      begin : data
         @(posedge scl); 
         read_bit = sda;
         @(negedge scl);
         read_op = DATA;
      end
      begin : stop
         @(posedge scl);
         @(posedge sda);
         read_op = STOP;
      end
   join_any
endtask

endinterface
