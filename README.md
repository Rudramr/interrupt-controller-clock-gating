# Interrupt Controller Design Using Clock Gating

## Overview

This project presents the design and implementation of an 8-line Interrupt Controller using Verilog HDL with integrated Clock Gating for low-power operation.

The controller efficiently handles multiple interrupt requests using:
- Fixed-priority interrupt servicing
- Mask register support
- Finite State Machine (FSM) based control
- Clock gating for reduced dynamic power consumption

The design was simulated and verified using Xilinx Vivado.

---

## Features

- 8-line interrupt handling
- Fixed priority encoder
- Interrupt masking support
- FSM controlled interrupt servicing
- Clock gated architecture
- Reduced switching activity
- Dynamic power optimization
- Testbench verification
- Waveform analysis

---

## Architecture

The interrupt controller consists of:

- Interrupt request lines (`irq[7:0]`)
- Mask register
- Priority encoder
- FSM controller
- Clock gating cell
- CPU interface

The FSM operates through the following states:

```text
IDLE -> CHECK -> SERVE -> WAIT_ACK -> CLEAR
```

Clock gating enables the clock only during active interrupt processing, reducing unnecessary switching activity during idle conditions.

---

## Project Structure

```text
interrupt-controller-design/
│
├── rtl/
│   ├── interrupt_controller.v
│   ├── icg.v
│
├── testbench/
│   ├── testbench.v
│
├── waveforms/
│   ├── simulation.png
│
├── docs/
│   ├── mini_project_report.pdf
│
├── README.md
└── .gitignore
```

---

## Technologies Used

- Verilog HDL
- Xilinx Vivado
- Vivado Simulator (XSim)
- Ubuntu Linux

---

## Simulation

### Compile

```bash
iverilog -o out rtl/*.v testbench/*.v
```

### Run

```bash
vvp out
```

### Open Waveform

```bash
gtkwave dump.vcd
```

---

## FSM Explanation

The interrupt controller operation is controlled using a Finite State Machine (FSM):

| State | Function |
|------|------|
| IDLE | Waits for interrupts |
| CHECK | Validates interrupt |
| SERVE | Sends interrupt to CPU |
| WAIT_ACK | Waits for CPU acknowledgment |
| CLEAR | Clears interrupt request |

---

## Clock Gating Technique

A latch-based clock gating mechanism is implemented to reduce dynamic power consumption.

### Without Clock Gating
- Clock continuously toggles
- Higher switching activity
- Higher dynamic power consumption

### With Clock Gating
- Clock active only during interrupt activity
- Reduced switching activity
- Lower dynamic power consumption

---

## Results

The clock-gated interrupt controller demonstrated:

- Reduced dynamic power consumption
- Improved energy efficiency
- Reduced unnecessary clock activity
- Reliable interrupt handling

Simulation results verified:
- Single interrupt handling
- Multiple simultaneous interrupts
- Interrupt masking
- Reset operation
- Acknowledgment handling

---

## Advantages

- Low power consumption
- Efficient interrupt management
- Scalable architecture
- Reliable FSM operation
- Suitable for embedded and low-power systems

---

## Limitations

- Slight increase in design complexity
- Fixed priority may cause starvation
- FPGA power reduction is limited compared to ASICs

---

## Future Improvements

- Round-robin priority scheduling
- Nested interrupt support
- FPGA implementation on hardware
- Advanced power optimization techniques

---

## Author

- M R Rudramoorthy

Department of Electronics and Communication Engineering  
RGUKT RK Valley

---

## References

- Digital Design — M. Morris Mano
- CMOS VLSI Design — Weste & Harris
- Computer Organization and Design — Patterson & Hennessy
