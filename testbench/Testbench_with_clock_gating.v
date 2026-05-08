`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 03/28/2026 12:24:53 PM
// Design Name: 
// Module Name: tb_interrupt
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_interrupt_controller;

// ---- DUT port connections ----
reg        clk;
reg        rst_n;
reg [7:0] irq;
reg [7:0] mask_in;
reg        cpu_write;
reg        ack;
wire       int_req;
wire [2:0] int_id;

// ---- Instantiate DUT ----
interrupt_controller DUT (
    .clk      (clk),
    .rst_n    (rst_n),
    .irq      (irq),
    .mask_in  (mask_in),
    .cpu_write(cpu_write),
    .ack      (ack),
    .int_req  (int_req),
    .int_id   (int_id)
);

// ---- Clock generation: 10ns period = 100 MHz ----
initial clk = 0;
always #5 clk = ~clk;  // toggle every 5ns

// ---- Task: apply CPU ACK after N cycles ----
task send_ack;
    input integer wait_cycles;
    begin
        repeat(wait_cycles) @(posedge clk);
        @(posedge clk);
        ack = 1'b1;   // pulse HIGH for exactly 1 cycle
        @(posedge clk);
        ack = 1'b0;
    end
endtask

// ---- Task: write mask register ----
task write_mask;
    input [7:0] val;
    begin
        @(posedge clk);
        mask_in   = val;
        cpu_write = 1'b1;
        @(posedge clk);
        cpu_write = 1'b0;
    end
endtask

// ---- Main stimulus ----
initial begin
    // Create VCD waveform dump for GTKWave / Vivado
    $dumpfile("interrupt_controller.vcd");
    $dumpvars(0, tb_interrupt_controller);

    // ---- Initial state ----
    rst_n     = 0;
    irq       = 8'h00;
    mask_in   = 8'hFF;
    cpu_write = 0;
    ack       = 0;

    // ==================================================
    //  SCENARIO 1: Reset Check
    //  Expected: int_req=0, int_id=0, state=IDLE
    // ==================================================
    $display("\n--- SCENARIO 1: Reset Check ---");
    repeat(4) @(posedge clk);
    rst_n = 1;                        // release reset
    repeat(3) @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 0, 0)",
             $time, int_req, int_id);
    
    // ==================================================
    //  SCENARIO 2: Single IRQ - IRQ3 (Keyboard)
    //  Steps: assert irq[3] → wait for int_req → send ACK
    //  Expected: int_req=1, int_id=3 during WAIT_ACK
    // ==================================================
    $display("\n--- SCENARIO 2: Single IRQ3 (Keyboard) ---");
    repeat(2) @(posedge clk);
    irq = 8'b0000_1000;               // assert IRQ3

    // Wait until int_req goes HIGH (SERVE state)
    @(posedge int_req);
    @(posedge clk);  // settle 1 cycle
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 3)",
             $time, int_req, int_id);

    // CPU reads int_id, processes ISR, sends ACK after 5 cycles
    send_ack(5);
    irq = 8'h00;                       // peripheral releases IRQ line
    repeat(4) @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 0, 0 - CLEAR done)",
             $time, int_req, int_id);

    // ==================================================
    //  SCENARIO 3: Masked IRQ
    //  Mask bit 3 → IRQ3 should be invisible to controller
    //  Expected: int_req stays 0 even with irq[3]=1
    // ==================================================
    $display("\n--- SCENARIO 3: Masked IRQ3 ---");
    write_mask(8'b1111_0111);         // disable IRQ3 (bit 3 = 0)
    repeat(2) @(posedge clk);
    irq = 8'b0000_1000;               // assert IRQ3 (masked)
    repeat(8) @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 0, 0 - masked!)",
             $time, int_req, int_id);
    irq = 8'h00;
    write_mask(8'hFF);                // restore all enabled
    repeat(2) @(posedge clk);

    // ==================================================
    //  SCENARIO 4: Simultaneous IRQs (IRQ1 + IRQ5)
    //  Priority encoder should select IRQ1 (lower index = higher priority)
    //  Expected: int_req=1, int_id=1
    // ==================================================
    $display("\n--- SCENARIO 4: Simultaneous IRQ1 + IRQ5 ---");
    irq = 8'b0010_0010;  // IRQ1 (bit1) AND IRQ5 (bit5) both asserted
    @(posedge int_req);
    @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 1 - IRQ1 wins)",
             $time, int_req, int_id);
    send_ack(3);

    // After IRQ1 serviced, IRQ5 should now be served
    irq = 8'b0010_0000;  // only IRQ5 remains asserted
    @(posedge int_req);
    @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 5 - IRQ5 next)",
             $time, int_req, int_id);
    send_ack(3);
    irq = 8'h00;
    repeat(4) @(posedge clk);

    // ==================================================
    //  SCENARIO 5: Back-to-back IRQs (IRQ0 then IRQ7)
    //  IRQ0 fired first, then IRQ7 during WAIT_ACK
    //  Expected: IRQ0 served first, IRQ7 queued and served after
    // ==================================================
    $display("\n--- SCENARIO 5: Back-to-back IRQ0 then IRQ7 ---");
    irq = 8'b0000_0001;  // IRQ0 (Timer)
    @(posedge int_req);
    @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 0 - IRQ0)",
             $time, int_req, int_id);

    // IRQ7 arrives while we're still in WAIT_ACK for IRQ0
    @(posedge clk);
    irq = 8'b1000_0001;  // IRQ0 still + IRQ7 now asserted
    send_ack(2);          // ACK for IRQ0
    irq = 8'b1000_0000;  // clear IRQ0, IRQ7 still pending

    @(posedge int_req);
    @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 7 - IRQ7)",
             $time, int_req, int_id);
    send_ack(3);
    irq = 8'h00;
    repeat(4) @(posedge clk);

    // ==================================================
    //  SCENARIO 6: Reset during WAIT_ACK
    //  System resets while holding int_req HIGH.
    //  IRQ line still asserted → interrupt re-delivered after reset.
    //  Expected: FSM returns to IDLE, then re-detects and serves again.
    // ==================================================
    $display("\n--- SCENARIO 6: Reset during WAIT_ACK ---");
    irq = 8'b0001_0000;  // IRQ4 (Mouse)
    @(posedge int_req);
    @(posedge clk);
    $display("T=%0t  Asserting reset while int_req=%b", $time, int_req);
    rst_n = 0;           // reset mid-flight
    repeat(3) @(posedge clk);
    rst_n = 1;           // release reset - irq[4] still asserted
    @(posedge int_req);  // interrupt re-delivered!
    @(posedge clk);
    $display("T=%0t  int_req=%b int_id=%0d  (expect: 1, 4 - re-delivered)",
             $time, int_req, int_id);
    send_ack(3);
    irq = 8'h00;
    repeat(6) @(posedge clk);

    $display("\n=== ALL SCENARIOS COMPLETE ===");
    $finish;
end

// ---- Waveform monitor: print key transitions ----
always @(posedge int_req)
    $display("  [MONITOR] T=%0t  int_req ROSE - int_id=%0d (%s)",
             $time, int_id,
             int_id==0?"Timer":int_id==1?"UART":int_id==2?"DMA":
             int_id==3?"Keyboard":int_id==4?"Mouse":int_id==5?"Disk":
             int_id==6?"Network":"USB");

always @(negedge int_req)
    $display("  [MONITOR] T=%0t  int_req FELL - CLEAR complete", $time);

always @(posedge ack)
    $display("  [MONITOR] T=%0t  ACK received by controller", $time);

endmodule
