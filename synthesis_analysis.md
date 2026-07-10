# UCI Protocol Layer - Synthesis Analysis and Implementation Discussion

## Overall Architecture Overview

The UCI protocol wrapper serves as a unified protocol convergence layer, facilitating seamless conversion between three distinct protocol domains: PCIe TLPs (Transaction Layer Packets), CXL protocol packets, and UIce FLITs (Flow Control Units). The top-level wrapper module orchestrates the interaction between the PCIe protocol engine and the CXL protocol engine through a sophisticated round-robin arbitration scheme, ensuring fair bandwidth allocation and preventing protocol starvation.

## Data Path Architecture

### PCIe Protocol Engine - TLP to FLIT Conversion

The PCIe protocol engine implements a bidirectional bridge for protocol conversion. During the TLP-to-FLIT conversion phase, incoming TLPs traverse the following processing stages: TLP reception, TLP buffering via a BRAM-based FIFO, protocol conversion, and transmission via the FDI interface. Upon arrival at the module, each TLP's payload, header information, and validity signals are assembled into a pcie_tlp_pack structure and enqueued into the TLP receive FIFO. After two latency cycles for FIFO synchronization, the buffered TLP is forwarded to the PCIe conversion core. Within this conversion stage, the TLP is transformed into the UCI FLIT format according to the relevant protocol specifications, and the converted packet is subsequently transmitted to the upstream arbiter via the FDI TX path. The FLIT-to-TLP conversion path mirrors this architecture, with data flowing through FDI RX reception, conversion processing, FIFO buffering, and final TLP output to the user logic layer. This symmetric bidirectional structure ensures consistent latency characteristics and protocol compliance in both transmission and reception directions.

### CXL Multi-Protocol Engine Integration

The CXL protocol engine extends the framework to support three distinct CXL protocol variants: CXL.io, CXL.mem, and CXL.cache. Each protocol operates with its own specific data width and packet structure—CXL.io and CXL.mem employ 256-bit payloads for I/O transactions and 512-bit payloads for memory and cache operations respectively. The CXL engine incorporates independent state machines and FIFO structures for each protocol variant, enabling concurrent handling of heterogeneous traffic. From the perspective of the wrapper's arbiter, the CXL engine presents a unified interface, with protocol-specific multiplexing occurring internally. This design choice simplifies the top-level arbitration logic while maintaining the flexibility to optimize each CXL variant independently.

## Arbitration and Multiplexing Strategy

The wrapper implements a token-based round-robin arbitration mechanism for FDI TX traffic, alternating priority between PCIe and CXL protocol engines on alternate idle cycles. This approach prevents lower-bandwidth protocols from being starved while maintaining deterministic scheduling behavior. On the receive path, protocol identification is performed through inspection of the protocol_id field in the FDI packet header, enabling stateless demultiplexing of incoming packets to their respective protocol engines. For the UL TX path (transmission to upper layers), the wrapper employs a 4-way round-robin selector among the four protocol instances (PCIe, CXL.io, CXL.mem, and CXL.cache), with the round-robin counter incrementing on each idle state transition.

## Synthesis Results and Resource Analysis

The design was synthesized to a 130nm standard cell library (IHP SG13G2 technology node) using Yosys, yielding the following resource metrics:

**Area Breakdown:**
- **Total Cell Area:** 5,730,572 µm² (approximately 5.73 mm²)
- **Sequential Logic Area:** 410,183 µm² (7.16% of total)
- **Combinational Logic Area:** 5,320,389 µm² (92.84% of total)

**Major Resource Components:**

1. **Memory Elements (SRAM):**
   - 63 × 512×32-bit SRAM macros (RM_IHPSG13_1P_512x32_c2_bm_bist): 5.02×10⁶ µm²
   - These memories constitute the BRAM-based FIFO storage for protocol conversion buffering
   - Total memory contribution: ~87.6% of chip area

2. **Sequential Logic:**
   - 8,373 D-flip-flops (sg13g2_dfrbpq_1): 4.1×10⁵ µm²
   - These elements implement the state machines and control logic across all protocol engines

3. **Combinational Logic Gates:**
   - 8,531 AND-OR-Invert cells (sg13g2_a21oi_1): 7.74×10⁴ µm²
   - 5,402 AND-AND-OR-Invert cells (sg13g2_a22oi_1): 5.86×10⁴ µm²
   - 6,170 OR-AND-Invert cells (sg13g2_o21ai_1): 5.6×10⁴ µm²
   - Additional support logic including NAND, NOR, and XOR gates totaling ~312k µm²

**Cell Count Distribution:**
- Total cells: 43,462
- Combinational cells: ~24,200 (56%)
- Sequential cells (flip-flops): 8,373 (19%)
- Memory macros: 63 (0.1%)

## Design Efficiency Discussion

The predominant memory contribution reflects the intentional design choice to employ BRAM-based FIFOs for protocol conversion buffering, which trades sequential area for reduced latency and improved throughput. The relatively modest sequential logic footprint (7.16%) indicates that the majority of area is devoted to data storage and combinational protocol conversion logic, which is characteristic of bandwidth-optimized packet processing architectures. The gate-level analysis reveals that the combinational logic is dominated by complex cells (AND-OR-Invert, AND-AND-OR-Invert variants), suggesting heavy utilization of multi-level carry/propagate logic for arithmetic and multiplexing operations inherent to packet header manipulation and arbitration logic.

## Performance Characteristics

The 130nm implementation achieves a compact form factor suitable for integration into System-on-Chip (SoC) designs targeting data center and edge computing applications. The modest core area of approximately 5.7 mm², combined with multiple independent protocol engines, positions this UCI protocol layer as a scalable solution for systems requiring simultaneous support for PCIe, CXL, and potential future protocol extensions within power and area budgets typical of mainstream SoC implementations.

