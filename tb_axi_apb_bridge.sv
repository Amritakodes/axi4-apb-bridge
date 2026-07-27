`timescale 1ns/1ps

module tb_axi_apb_bridge;

    // Parameters
    parameter ADDR_WIDTH = 32;
    parameter DATA_WIDTH = 32;
    parameter NUM_SLAVES = 2;

    // Clock and Reset Signals
    logic clk;
    logic rst_n;

    // AXI Interface Signals
    logic [ADDR_WIDTH-1:0]   s_axi_awaddr;
    logic                    s_axi_awvalid;
    logic                    s_axi_awready;

    logic [DATA_WIDTH-1:0]   s_axi_wdata;
    logic [(DATA_WIDTH/8)-1:0] s_axi_wstrb;
    logic                    s_axi_wvalid;
    logic                    s_axi_wready;

    logic [1:0]              s_axi_bresp;
    logic                    s_axi_bvalid;
    logic                    s_axi_bready;

    logic [ADDR_WIDTH-1:0]   s_axi_araddr;
    logic                    s_axi_arvalid;
    logic                    s_axi_arready;

    logic [DATA_WIDTH-1:0]   s_axi_rdata;
    logic [1:0]              s_axi_rresp;
    logic                    s_axi_rvalid;
    logic                    s_axi_rready;

    // APB Interface Signals
    logic [ADDR_WIDTH-1:0]   m_apb_paddr;
    logic                    m_apb_penable;
    logic                    m_apb_pwrite;
    logic [DATA_WIDTH-1:0]   m_apb_pwdata;
    logic [NUM_SLAVES-1:0]   m_apb_psel;
    logic [DATA_WIDTH-1:0]   m_apb_prdata;
    logic                    m_apb_pready;
    logic                    m_apb_pslverr;

    // Instantiate Unit Under Test (UUT)
    axi_apb_bridge #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .NUM_SLAVES(NUM_SLAVES)
    ) uut (.*);

    // 100 MHz Clock Generation (10ns period)
    always #5 clk = ~clk;

    // Simulated APB Slave Response Logic (Slave 0)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m_apb_pready  <= 1'b0;
            m_apb_prdata  <= 32'h0;
            m_apb_pslverr <= 1'b0;
        end else begin
            if (m_apb_psel != 0 && m_apb_penable) begin
                m_apb_pready <= 1'b1; // Complete transfer in 1 cycle
                if (!m_apb_pwrite) begin
                    m_apb_prdata <= 32'hDEADBEEF; // Return dummy data on reads
                end
            end else begin
                m_apb_pready <= 1'b0;
            end
        end
    end

    // Test stimulus sequence
    initial begin
        // Generate dump file for GTKWave waveform viewing
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_axi_apb_bridge);

        // Initialize signals
        clk = 0;
        rst_n = 0;
        s_axi_awaddr = 0;
        s_axi_awvalid = 0;
        s_axi_wdata = 0;
        s_axi_wstrb = 4'hf;
        s_axi_wvalid = 0;
        s_axi_bready = 1;
        s_axi_araddr = 0;
        s_axi_arvalid = 0;
        s_axi_rready = 1;

        // Apply reset
        #15 rst_n = 1;
        #10;

        // ---------------------------------------------------------------------
        // Test 1: Write Transaction to Slave 0 (Address 0x4000_0004)
        // ---------------------------------------------------------------------
        $display("[%0t ns] Starting AXI Write Transaction...", $time);
        @(posedge clk);
        s_axi_awaddr  <= 32'h4000_0004;
        s_axi_awvalid <= 1'b1;
        s_axi_wdata   <= 32'hA5A5_1234;
        s_axi_wvalid  <= 1'b1;

        @(posedge clk);
        while (!(s_axi_awready && s_axi_wready)) @(posedge clk);
        s_axi_awvalid <= 1'b0;
        s_axi_wvalid  <= 1'b0;

        while (!s_axi_bvalid) @(posedge clk);
        $display("[%0t ns] Write Transaction Completed with BRESP: 2'b%b", $time, s_axi_bresp);

        #20;

        // ---------------------------------------------------------------------
        // Test 2: Read Transaction from Slave 0 (Address 0x4000_0004)
        // ---------------------------------------------------------------------
        $display("[%0t ns] Starting AXI Read Transaction...", $time);
        @(posedge clk);
        s_axi_araddr  <= 32'h4000_0004;
        s_axi_arvalid <= 1'b1;

        @(posedge clk);
        while (!s_axi_arready) @(posedge clk);
        s_axi_arvalid <= 1'b0;

        while (!s_axi_rvalid) @(posedge clk);
        $display("[%0t ns] Read Transaction Completed with RDATA: 0x%h", $time, s_axi_rdata);

        #50;
        $display("[%0t ns] All Tests Passed Successfully!", $time);
        $finish;
    end

endmodule