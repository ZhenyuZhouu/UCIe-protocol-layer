package ucie_pkg;

	localparam int MAX_UL_HEADER_WIDTH = 1024;

	typedef enum logic [2:0]{
		Reserved			= 3'b000,
		PROTOCOL_PCIE		= 3'b001,
		PROTOCOL_CXL_CACHE	= 3'b010,
		PROTOCOL_CXL_MEM	= 3'b011,
		PROTOCOL_CXL_IO		= 3'b100
	} protocol_type_pack;
	
    typedef struct packed {
    	protocol_type_pack	protocol_id;
        logic [15:0]        rsvd;        // 保留位
        logic [3:0]         tc;          // 流量分类 (Traffic Class)
        logic [51:0]        address;     // 物理地址 (52位物理地址，极其重要！)
        logic [15:0]        tag;         // 事务标签 (Outstanding Tracking 用)
        logic [1:0]         mem_type;    // 内存类型 (Volatile / Persistent)
        logic [3:0]         meta_field;  // 元数据 (状态机用)
        logic               valid;       // Slot 有效位
    } cxl_mem_header_pack;

	typedef enum logic [4:0]{
		TLP_MEM_READ_32			= 5'b00000,
		TLP_MEM_WRITE_32		= 5'b00001,
		TLP_MEM_READ_64			= 5'b00010,
		TLP_MEM_WRITE_64		= 5'b00011,
		TLP_IO_READ				= 5'b00100,
		TLP_IO_WRITE			= 5'b00101,
		TLP_COMPLETION			= 5'b00110,
		TLP_COMPLETION_D		= 5'b00111
	}	tlp_typ_pack;
	
	typedef enum logic [1:0]{
		noDATA_3DW				= 2'b00,
		noDATA_4DW				= 2'b01,
		DATA_3DW				= 2'b10,
		DATA_4DW				= 2'b11
	} tlp_fmt_pack;

	typedef struct packed{
    	protocol_type_pack					protocol_id;
    	logic [MAX_UL_HEADER_WIDTH-1:0]		raw_header;
    } ul_generic_header_pack;
	
	typedef enum logic [0:0]{
		start_seg		= 1'b1,
		not_a_start		= 1'b0
	} SOT_pkg;
	
	typedef enum logic [0:0]{
		end_seg			= 1'b1,
		not_a_end		= 1'b0
	} EOT_pkg;
	
	typedef enum logic [2:0] {
		TLP_FRAGMENT	= 3'b000,
		TLP_START		= 3'b001,
		TLP_END			= 3'b010,
		TLP_START_ONLY	= 3'b011
	} flit_typ_pack;
	
	typedef enum logic [2:0] {
		FLIT_68B_STD	= 3'b000,
		FLIT_256B_STD	= 3'b001
	} flit_fmt_pack;
	
	typedef struct packed{
		protocol_type_pack	protocol_id;
		tlp_fmt_pack		fmt;     //length of header
		tlp_typ_pack		typ;     //TLP type
		logic[9:0]			length;  //length of payload in DW
		logic[5:0]			tag;
	} pcie_tlp_header_pack;
	
	typedef struct packed{
		protocol_type_pack			protocol_id;
		flit_fmt_pack				fmt;
		flit_typ_pack				typ;
		logic[9:0]					length;
	} ucie_flit_header_pack;

    typedef struct packed {
        logic [255:0]        data;
        pcie_tlp_header_pack header;
        logic                done;
        logic				 valid;
        logic[31:0]          timestamp;
    } pcie_tlp_pack;
    
    typedef struct packed {
        logic [255:0] data;
        ucie_flit_header_pack  header;
        logic                  done;
        logic				   valid;
        logic[31:0]            timestamp;
    } ucie_flit_pack;

 	typedef struct packed {
 		protocol_type_pack	protocol_id;
        logic [35:0]        rsvd;
        logic [51:0]        address;     // 主机要求检查的地址
        logic [15:0]        cqid;
        logic [4:0]         opcode;      // 监听指令 (比如 SnpData, SnpInv)
        logic               valid;
    } cxl_cache_header_pack;

    typedef struct packed {
        logic [511:0]           data;
        cxl_cache_header_pack   header;
        logic                   valid;
    } cxl_cache_pack;

    typedef struct packed {
        logic [511:0]           data;
        cxl_mem_header_pack     header;
        logic                   valid;
    } cxl_mem_pack;

endpackage