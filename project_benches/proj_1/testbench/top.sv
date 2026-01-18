`timescale 1ns / 10ps
module top();
`ifdef TERMINAL
`define displayY(x) $display("\033[93m%s\033[0m",x);
`else
`define displayY(x) $display("%s",x);
`endif
parameter int WB_ADDR_WIDTH = 2;
parameter int WB_DATA_WIDTH = 8;

// ****************************************************************************
// define your parameter below

parameter int TOTAL_TIME = 100000000;

parameter int NUM_I2C_BUSSES = 1;
parameter int I2C_ADDRESS_BITS = 7;
parameter int I2C_DATA_BITS = 8;
parameter int I2C_TARGET_ADDR = 7'h22;

// ****************************************************************************
// Define variable

bit  clk;
bit  rst = 1'b1;
wire cyc;
wire stb;
wire we;
tri ack;
wire [WB_ADDR_WIDTH-1:0] adr;
wire [WB_DATA_WIDTH-1:0] dat_wr_o;
wire [WB_DATA_WIDTH-1:0] dat_rd_i;
wire irq;
tri  [NUM_I2C_BUSSES-1:0] scl;
tri  [NUM_I2C_BUSSES-1:0] sda;

// ****************************************************************************
//  Define Your Data Type below

typedef enum bit {P = 1, NP = 0} whattoprint;

typedef enum bit { r =1, w=0 } operation_type;

typedef enum logic [1:0] {
    CSR         = 2'd0,
    DPR         = 2'd1,
    CMDR        = 2'd2,
    FSMR        = 2'd3,
    X           = 2'dx
} wb_reg_map_t;

typedef enum logic [2:0] {
    CMD_SET_BUS     = 3'b110,
    CMD_START       = 3'b100,
    CMD_WRITE       = 3'b001,
    CMD_STOP        = 3'b101,
    CMD_READ_W_NAK  = 3'b011,
    CMD_READ_W_AK   = 3'b010,
    CMD_WAIT        = 3'b000,
    XX              = 3'dx
} cmd_opcode_t;

typedef enum bit [7:0] {
    CSR_E           = 8'b10000000,
    CSR_IE          = 8'b01000000,
    CSR_BB          = 8'b00100000,
    CSR_BC          = 8'b00010000,
    CSR_BUS_ID      = 8'b00001111
} iicmb_csr_t;

string  map_reg_ofst_name [ wb_reg_map_t ] = '{
    CSR             :   "CSR" ,
    DPR             :   "DPR" ,
    CMDR            :   "CMDR",
    FSMR            :   "FSMR"
};
string  map_cmd_name [ cmd_opcode_t ] = '{
    CMD_SET_BUS     :   "CMD_SET_BUS",
    CMD_START       :   "CMD_START",
    CMD_WRITE       :   "CMD_WRITE",
    CMD_STOP        :   "CMD_STOP",
    CMD_READ_W_NAK  :   "CMD_READ_W_NAK",
    CMD_READ_W_AK   :   "CMD_READ_W_AK",
    CMD_WAIT        :   "CMD_WAIT"
};

string  enable_label [ bit ] = '{ 0: "READ", 1: "WRITE" };
string  operation_label [ bit ] = '{ 1: "READ", 0: "WRITE" };

integer             i,j,k;
whattoprint         pflag = NP;
wb_reg_map_t        adr_temp;
cmd_opcode_t        dat_o_enum;

assign adr_temp = wb_reg_map_t'(adr);
assign dat_o_enum = (adr_temp == CMDR)? cmd_opcode_t'(dat_wr_o) : XX ;

// ****************************************************************************
// Instantiate the I2C slave Bus Functional Model
i2c_if      #(
    .ADDR_BIT_SIZE(I2C_ADDRESS_BITS),
    .DATA_BIT_SIZE(I2C_DATA_BITS),
    .DEVICE_I2C_ADDR(I2C_TARGET_ADDR)
)
i2c_bus (
  // Slave signals
  .clk_signal(scl[0]),
  .data_signal(sda[0])
);
// ****************************************************************************
// Instantiate the Wishbone master Bus Functional Model
wb_if       #(
      .ADDR_WIDTH(WB_ADDR_WIDTH),
      .DATA_WIDTH(WB_DATA_WIDTH)
)
wb_bus (
  // System sigals
  .clk_i(clk),
  .rst_i(rst),
  // Master signals
  .cyc_o(cyc),
  .stb_o(stb),
  .ack_i(ack),
  .adr_o(adr),
  .we_o(we),
  // Slave signals
  .cyc_i(),
  .stb_i(),
  .ack_o(),
  .adr_i(),
  .we_i(),
  // Shred signals
  .dat_o(dat_wr_o),
  .dat_i(dat_rd_i)
  );


// ****************************************************************************
// Instantiate the DUT - I2C Multi-Bus Controller
\work.iicmb_m_wb(str) #(.g_bus_num(NUM_I2C_BUSSES)) DUT
  (
    // ------------------------------------
    // -- Wishbone signals:
    .clk_i(clk),         // in    std_logic;                            -- Clock
    .rst_i(rst),         // in    std_logic;                            -- Synchronous reset (active high)
    // -------------
    .cyc_i(cyc),         // in    std_logic;                            -- Valid bus cycle indication
    .stb_i(stb),         // in    std_logic;                            -- Slave selection
    .ack_o(ack),         //   out std_logic;                            -- Acknowledge output
    .adr_i(adr),         // in    std_logic_vector(1 downto 0);         -- Low bits of Wishbone address
    .we_i(we),           // in    std_logic;                            -- Write enable
    .dat_i(dat_wr_o),    // in    std_logic_vector(7 downto 0);         -- Data input
    .dat_o(dat_rd_i),    //   out std_logic_vector(7 downto 0);         -- Data output
    // ------------------------------------
    // ------------------------------------
    // -- Interrupt request:
    .irq(irq),           //   out std_logic;                            -- Interrupt request
    // ------------------------------------
    // ------------------------------------
    // -- I2C master interfaces:
    .scl_i(scl),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Clock inputs
    .sda_i(sda),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Data inputs
    .scl_o(scl),         //   out std_logic_vector(0 to g_bus_num - 1); -- I2C Clock outputs
    .sda_o(sda)          //   out std_logic_vector(0 to g_bus_num - 1)  -- I2C Data outputs
    // ------------------------------------
  );

initial    $timeformat(-9, 2, " ns", 6);
// ****************************************************************************
// Clock generator
initial begin : clk_gen
    clk = 0;
    forever #5 clk = ~clk;
end

// ****************************************************************************
// Reset generator
initial begin : rst_gen
    #113 rst = 0;
end

// ****************************************************************************
// Monitor Wishbone bus and display transfers in the transcript
// initial begin : wb_monitoring
//     logic [WB_ADDR_WIDTH-1:0] addr;
//     logic [WB_DATA_WIDTH-1:0] data;
//     logic we_display;

    // initial begin : wb_monitoring
    // $timeformat(-9, 2, "ns", 6);
    // forever begin
    // wb_bus.master_monitor(addr, data, we_display);
    // #10;
    // $display("addr: %h, data: %h, we: %b", addr, data, we_display);
    // end
    // end 
// end
// ****************************************************************************
// Define the flow of the simulation
task wait_done();
    logic [WB_DATA_WIDTH-1:0] data;
    wait(irq);
    wb_bus.master_read(CMDR,data);
endtask

initial begin : wishbone_bus
    @(negedge rst);
    repeat(3) @(posedge clk);
    wb_bus.master_write( CSR, CSR_E | CSR_IE );

    wb_bus.master_write( DPR,8'h05 );

    wb_bus.master_write( CMDR, {5'bx,CMD_SET_BUS} );
    wait_done();

//============  32 writes =======================

    wishbone_initiate();
    wishbone_send_data( {I2C_TARGET_ADDR, w} );
    for(int i=0;i< 32 ;i=i+1)
        wishbone_send_data( i, NP );
    wishbone_terminate();

//==============  32 reads ========================
 
    wishbone_initiate();
    wishbone_send_data( {I2C_TARGET_ADDR, r} );
    for(int i=0;i< 32;i=i+1) begin
        automatic bit [I2C_DATA_BITS-1:0] data;
        wishbone_receive_data( data, NP, (i==32-1) );
        assert( data == (8'd100 + i) ) begin end else $fatal("incorrect data");
    end
    wishbone_terminate();

//===================  64 transfers =========================

    for(int i=0;i< 64 ;i=i+1) begin
        automatic bit [I2C_DATA_BITS-1:0] data;
        wishbone_initiate();
        wishbone_send_data( {I2C_TARGET_ADDR, w} );
        wishbone_send_data( 8'd64 + i, NP );
        wishbone_initiate();
        wishbone_send_data( {I2C_TARGET_ADDR, r} );
        wishbone_receive_data( data, NP );
        assert( data == (8'd63 - i) ) begin end else $fatal("incorrect data");
    end
    wishbone_terminate();
    #2000 $finish;
end

task wishbone_initiate();
    wb_bus.master_write( CMDR, {5'bx,CMD_START} );
    wait_done();
endtask

task wishbone_terminate();
    wb_bus.master_write( CMDR, {5'bx,CMD_STOP} );
    wait_done();
endtask

task wishbone_send_data( input logic [WB_DATA_WIDTH-1:0] data_w, input whattoprint p_enable=NP );

    wb_bus.master_write(DPR, data_w );
    wb_bus.master_write(CMDR, {5'bx,CMD_WRITE} );
    wait_done();
    if(p_enable) $display("data : %d",data_w );
endtask

task wishbone_receive_data( output logic [WB_DATA_WIDTH-1:0] data, input whattoprint p_enable=NP, input logic last=1  );

    wb_bus.master_write( CMDR, {5'bx, CMD_READ_W_AK ^ last } );
    wait_done();

    wb_bus.master_read( DPR, data );
    if(p_enable) $display("data : %d", data );

    //$display("[info] wb master read DPR, data =%x =%b",data_r,data);
endtask

initial begin : time_limit_flow
#(TOTAL_TIME) $fatal("simulation time ends");
$finish;
end

initial begin : monitor_i2c_bus
    bit [I2C_ADDRESS_BITS-1:0] addr;
    bit op;
    bit [I2C_DATA_BITS-1:0] data [];
    #113    forever begin
        i2c_bus.monitor(addr,op,data);
        $display("I2C_BUS %s Transfer: addr = %h op   = %b data = %p ",operation_label[operation_type'(op)],addr,op, data);
    end
end

initial begin : driver_i2c_bus
    bit i2c_op;
    bit [I2C_DATA_BITS-1:0] write_data [];
    bit [I2C_DATA_BITS-1:0] read_data [];
    bit transfer_complete;

    // slave wait for master write
    i2c_bus.wait_for_i2c_transfer(i2c_op,write_data);
    foreach(write_data[i]) if ( i < 32 ) assert( i == write_data[i] ) begin end else $fatal("wrong write data!");


    // slave wait for master read
    i2c_bus.wait_for_i2c_transfer(i2c_op,write_data);
    if( i2c_op == r ) begin
        read_data = new [1];
        read_data[0] = 8'd100;
        do begin
            i2c_bus.provide_read_data(read_data,transfer_complete);
            read_data[0] = read_data[0] + 1;
        end while(!transfer_complete);
    end

    read_data = new [1];
    for(int i=0;i<64;i=i+1)begin

        // slave wait for master write
        i2c_bus.wait_for_i2c_transfer(i2c_op,write_data);
        assert( i2c_op == 0) begin end else $fatal("i2c_op is not write");
        assert( write_data[0] == (signed'(8'd64) + i) ) begin end else $fatal("write data not match");

        // slave wait for master read
        i2c_bus.wait_for_i2c_transfer(i2c_op,write_data);
        assert( i2c_op == 1) begin end else $fatal("i2c_op is not read");
        read_data[0] = 8'd63 - i;
        i2c_bus.provide_read_data( read_data , transfer_complete );
    end
end

endmodule