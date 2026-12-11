-------------------------------------------------------------------------------
-- File     : tmfn_mem_subsys_top.vhd
-- Module   : Wrapper ghep tron bo 5 khoi nho/dem (Khoi 1, 2, 3, 4, 9 + 2x1 Mux)
-- Project  : TinyMobileFaceNet-S2D Accelerator (Full-INT8, 18 tang)
-- Target   : AMD Spartan-7 XC7S25CSGA225-1 @ 100 MHz (LSI Design Contest Class 2)
-- Standard : VHDL-2008 / tuong thich VHDL-93 (pure ASCII)
--
-- Muc dich:
--   1. Ghep 5 khoi da hoan thien thanh phan he bo nho hoan chinh dung Datapath V2:
--        - u_ping_pong    : Khoi 1 (ping_pong_bram)    ->  8.0 RAMB36E1
--        - u_weight_buf   : Khoi 2 (weight_buffer)     ->  8.0 RAMB36E1
--        - u_param_buf    : Khoi 3 (param_buffer)      ->  1.0 RAMB36E1
--        - u_skip_bram    : Khoi 4 (skip_bram)         ->  1.0 RAMB36E1
--        - u_out_pack_emb : Khoi 9 (out_pack_emb_buf)  ->  0.0 RAMB36E1 (LUTRAM + 64 FF)
--        - Mux 2x1 Act_In : wr_data <= Img_Data_i when Img_sel='1' else Pack_64b
--      => Tong Block RAM Tile ky vong tren Vivado = 18.0 / 45 (40.0%)!
--   2. Tong hop Out-of-Context (-mode out_of_context) tren Vivado de kiem chung
--      du 18.0 BRAM va timing 100 MHz truoc khi code tiep 5 khoi con lai.
--   3. Co the tai su dung truc tiep trong tmfn_top.vhd sau nay.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tmfn_mem_subsys_top is
  port (
    CLK         : in  std_logic;
    RST_sync    : in  std_logic;

    -- Giao dien nap anh, trong so, tham so tu Host Bridge
    Img_Data_i  : in  std_logic_vector(63 downto 0);
    Img_Valid_i : in  std_logic;
    Wgt_Data_i  : in  std_logic_vector(63 downto 0);
    Wgt_Valid_i : in  std_logic;
    Prm_Data_i  : in  std_logic_vector(71 downto 0);
    Prm_Valid_i : in  std_logic;

    -- Tin hieu dieu khien tu tmfn_controller (FSM V2)
    Img_sel     : in  std_logic;
    Reg_clr     : in  std_logic;   -- Noi -> img_wr_clr
    Cfg_ld      : in  std_logic;   -- Noi -> w_wr_clr, p_wr_clr
    Bank_clr    : in  std_logic;
    Bank_tgl    : in  std_logic;
    Out_we      : in  std_logic;
    Skip_we     : in  std_logic;
    Emb_we      : in  std_logic;

    -- Bus dia chi tu AGU (Khoi 8) & cong doc Embedding tu Host
    act_addr    : in  std_logic_vector(10 downto 0);
    out_addr    : in  std_logic_vector(10 downto 0);  -- [8:0] dung chung cho skip_addr
    w_addr      : in  std_logic_vector(11 downto 0);
    prm_addr    : in  std_logic_vector(7 downto 0);
    ocg_in      : in  std_logic_vector(3 downto 0);
    Emb_Addr_i  : in  std_logic_vector(3 downto 0);

    -- Du lieu tu tang P4 cua Post_Proc_2DSP (Khoi 7) vao Out_Pack_Reg (Khoi 9a)
    v_p3        : in  std_logic;
    q_out       : in  std_logic_vector(7 downto 0);
    lane_d3     : in  std_logic_vector(2 downto 0);

    -- Ngo ra du lieu cung cap cho cac khoi tinh toan (Khoi 5, 6, 7) va Host
    Act_64b     : out std_logic_vector(63 downto 0);
    Wgt_64b     : out std_logic_vector(63 downto 0);
    Bias_32b    : out std_logic_vector(31 downto 0);
    M_32b       : out std_logic_vector(31 downto 0);
    Alpha_8b    : out std_logic_vector(7 downto 0);
    Skip_64b    : out std_logic_vector(63 downto 0);
    Emb_o       : out std_logic_vector(63 downto 0);
    Bank_sel_o  : out std_logic
  );
end entity tmfn_mem_subsys_top;

architecture rtl of tmfn_mem_subsys_top is

  signal pack_64b_s : std_logic_vector(63 downto 0);
  signal act_wr_din : std_logic_vector(63 downto 0);

begin

  -- 2x1 Mux (Act_In) theo dung Datapath V2 chuan
  act_wr_din <= Img_Data_i when Img_sel = '1' else pack_64b_s;

  -- Khoi 1: Ping-Pong BRAM (8.0 RAMB36E1)
  u_ping_pong : entity work.ping_pong_bram
    port map (
      CLK         => CLK,
      RST_sync    => RST_sync,
      Bank_clr    => Bank_clr,
      Bank_tgl    => Bank_tgl,
      Bank_sel_o  => Bank_sel_o,
      Img_sel     => Img_sel,
      Img_Valid_i => Img_Valid_i,
      img_wr_clr  => Reg_clr,
      Out_we      => Out_we,
      wr_addr     => out_addr,
      wr_data     => act_wr_din,
      rd_addr     => act_addr,
      Act_64b     => Act_64b
    );

  -- Khoi 2: Weight Buffer (8.0 RAMB36E1)
  u_weight_buf : entity work.weight_buffer
    port map (
      CLK         => CLK,
      RST_sync    => RST_sync,
      w_wr_clr    => Cfg_ld,
      Wgt_Data_i  => Wgt_Data_i,
      Wgt_Valid_i => Wgt_Valid_i,
      w_addr      => w_addr,
      Wgt_64b     => Wgt_64b
    );

  -- Khoi 3: Param Buffer (1.0 RAMB36E1)
  u_param_buf : entity work.param_buffer
    port map (
      CLK         => CLK,
      RST_sync    => RST_sync,
      p_wr_clr    => Cfg_ld,
      Prm_Data_i  => Prm_Data_i,
      Prm_Valid_i => Prm_Valid_i,
      prm_addr    => prm_addr,
      Bias_32b    => Bias_32b,
      M_32b       => M_32b,
      Alpha_8b    => Alpha_8b
    );

  -- Khoi 4: Skip BRAM (1.0 RAMB36E1)
  u_skip_bram : entity work.skip_bram
    port map (
      CLK       => CLK,
      RST_sync  => RST_sync,
      Skip_we   => Skip_we,
      skip_addr => out_addr(8 downto 0),
      Pack_64b  => pack_64b_s,
      Skip_64b  => Skip_64b
    );

  -- Khoi 9: Out_Pack_Reg (64 FF) + Emb_Out_Buf (16 x 64b LUTRAM, 0 BRAM)
  u_out_pack_emb : entity work.out_pack_emb_buf
    port map (
      CLK        => CLK,
      RST_sync   => RST_sync,
      v_p3       => v_p3,
      q_out      => q_out,
      lane_d3    => lane_d3,
      Emb_we     => Emb_we,
      ocg_in     => ocg_in,
      Emb_Addr_i => Emb_Addr_i,
      Pack_64b   => pack_64b_s,
      Emb_o      => Emb_o
    );

end architecture rtl;
