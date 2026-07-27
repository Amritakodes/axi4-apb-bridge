`timescale 1ns/1ps

module axi_apb_bridge #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter NUM_SLAVES = 2
)(
    input  logic                    clk,
    input  logic                    rst_n,

    // =========================================================================
    // AXI4-Lite Slave Interface
    // =========================================================================
    // Write Address Channel
    input  logic [ADDR_WIDTH-1:0]   s_axi_awaddr,
    input  logic                    s_axi_awvalid,
    output logic                    s_axi_awready,

    // Write Data Channel
    input  logic [DATA_WIDTH-1:0]   s_axi_wdata,
    input  logic [(DATA_WIDTH/8)-1:0] s_axi_wstrb,
    input  logic                    s_axi_wvalid,
    output logic                    s_axi_wready,

    // Write Response Channel
    output logic [1:0]              s_axi_bresp,  // 2'b00: OKAY, 2'b11: DECERR
    output logic                    s_axi_bvalid,
    input  logic                    s_axi_bready,

    // Read Address Channel
    input  logic [ADDR_WIDTH-1:0]   s_axi_araddr,
    input  logic                    s_axi_arvalid,
    output logic                    s_axi_arready,

    // Read Data Channel
    output logic [DATA_WIDTH-1:0]   s_axi_rdata,
    output logic [1:0]              s_axi_rresp,  // 2'b00: OKAY, 2'b11: DECERR
    output logic                    s_axi_rvalid,
    input  logic                    s_axi_rready,

    // =========================================================================
    // APB Master Interface
    // =========================================================================
    output logic [ADDR_WIDTH-1:0]   m_apb_paddr,
    output logic                    m_apb_penable,
    output logic                    m_apb_pwrite,
    output logic [DATA_WIDTH-1:0]   m_apb_pwdata,
    output logic [NUM_SLAVES-1:0]   m_apb_psel,
    input  logic [DATA_WIDTH-1:0]   m_apb_prdata,
    input  logic                    m_apb_pready,
    input  logic                    m_apb_pslverr
);

    // =========================================================================
    // FSM State Encoding
    // =========================================================================
    typedef enum logic [1:0] {
        ST_IDLE   = 2'b00,
        ST_SETUP  = 2'b01,
        ST_ACCESS = 2'b10
    } state_t;

    state_t state, next_state;

    // Internal Registers
    logic [ADDR_WIDTH-1:0] latched_addr;
    logic [DATA_WIDTH-1:0] latched_wdata;
    logic                  latched_write; // 1 = Write, 0 = Read
    logic                  addr_err;

    // =========================================================================
    // 1. Sequential State Register
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
        end else begin
            state <= next_state;
        end
    end

    // =========================================================================
    // 2. Next-State Combinational Logic
    // =========================================================================
    always_comb begin
        next_state = state;

        case (state)
            ST_IDLE: begin
                // Prioritize write over read if both are requested at the exact same cycle
                if (s_axi_awvalid && s_axi_wvalid) begin
                    next_state = ST_SETUP;
                end else if (s_axi_arvalid) begin
                    next_state = ST_SETUP;
                end
            end

            ST_SETUP: begin
                // Transition to ACCESS state on the next clock cycle (APB specification)
                next_state = ST_ACCESS;
            end

            ST_ACCESS: begin
                // Stay in ACCESS until APB slave asserts PREADY
                if (m_apb_pready) begin
                    next_state = ST_IDLE;
                end
            end

            default: next_state = ST_IDLE;
        endcase
    end

    // =========================================================================
    // 3. Address and Data Latching Logic
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            latched_addr  <= '0;
            latched_wdata <= '0;
            latched_write <= 1'b0;
        end else if (state == ST_IDLE) begin
            if (s_axi_awvalid && s_axi_wvalid) begin
                latched_addr  <= s_axi_awaddr;
                latched_wdata <= s_axi_wdata;
                latched_write <= 1'b1;
            end else if (s_axi_arvalid) begin
                latched_addr  <= s_axi_araddr;
                latched_write <= 1'b0;
            end
        end
    end

// =========================================================================
    // 4. Address Decoder & APB Target Select
    // =========================================================================
    // Extract upper address bits using a wire/assign to make Icarus Verilog happy
    logic [19:0] addr_page;
    assign addr_page = latched_addr[31:12];

    always_comb begin
        m_apb_psel = '0;
        addr_err   = 1'b0;

        if (state == ST_SETUP || state == ST_ACCESS) begin
            case (addr_page)
                20'h4000_0: m_apb_psel[0] = 1'b1; // Slave 0 Map: 0x4000_0000 - 0x4000_0FFF
                20'h4001_0: m_apb_psel[1] = 1'b1; // Slave 1 Map: 0x4001_0000 - 0x4001_0FFF
                default:    addr_err      = 1'b1; // Address out of memory map range
            endcase
        end
    end

    // Drive APB Output Bus
    assign m_apb_paddr   = latched_addr;
    assign m_apb_pwdata  = latched_wdata;
    assign m_apb_pwrite  = latched_write;
    assign m_apb_penable = (state == ST_ACCESS);

    // =========================================================================
    // 5. AXI Control Handshake Output Logic
    // =========================================================================
    // AXI Ready Signals
    assign s_axi_awready = (state == ST_IDLE) && (s_axi_awvalid && s_axi_wvalid);
    assign s_axi_wready  = (state == ST_IDLE) && (s_axi_awvalid && s_axi_wvalid);
    assign s_axi_arready = (state == ST_IDLE) && (!s_axi_awvalid) && s_axi_arvalid;

    // AXI Write Response Channel
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axi_bvalid <= 1'b0;
            s_axi_bresp  <= 2'b00;
        end else begin
            if (state == ST_ACCESS && m_apb_pready && latched_write) begin
                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= (addr_err || m_apb_pslverr) ? 2'b11 : 2'b00; // 2'b11 = DECERR
            end else if (s_axi_bready && s_axi_bvalid) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // AXI Read Response Channel
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rresp  <= 2'b00;
            s_axi_rdata  <= '0;
        end else begin
            if (state == ST_ACCESS && m_apb_pready && !latched_write) begin
                s_axi_rvalid <= 1'b1;
                s_axi_rdata  <= m_apb_prdata;
                s_axi_rresp  <= (addr_err || m_apb_pslverr) ? 2'b11 : 2'b00; // 2'b11 = DECERR
            end else if (s_axi_rready && s_axi_rvalid) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

endmodule