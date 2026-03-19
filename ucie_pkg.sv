package ucie_pkg;


	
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
	
	typedef enum logic [2:0]{
		Reserved			= 3'b000,
		PROTOCOL_PCIE		= 3'b001,
		PROTOCOL_CXL		= 3'b010,
		PROTOCOL_STREAMING	= 3'b011
	} protocol_type_pack;
	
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
		tlp_fmt_pack		fmt;     //length of header
		tlp_typ_pack		typ;     //TLP type
		logic[9:0]			length;  //length of payload in DW
		logic[5:0]			tag;
	} pcie_tlp_header_pack;
	
	typedef struct packed{
		protocol_type_pack			protocol_id;//"000"Reserved, "001"PCIe TLP Mode, "010"CXL, "011"Streaming Mode
		flit_fmt_pack				fmt;
		flit_typ_pack				typ;
	} ucie_flit_header_pack;
endpackage;

    typedef struct packed {
        logic [255:0]        data;
        pcie_tlp_header_pack header;
        logic                valid;
        logic[31:0]          timestamp;
    } pcie_tlp_pack;
    
    typedef struct packed {
        logic [FLIT_WIDTH-1:0] data;
        ucie_flit_header_pack  header;
        logic                  valid;
        logic[31:0]            timestamp;
    } ucie_flit_pack;