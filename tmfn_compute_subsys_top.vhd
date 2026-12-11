-------------------------------------------------------------------------------
-- File     : tmfn_compute_subsys_top.vhd
-- Module   : Wrapper ghep tron bo phan he tinh toan (Khoi 5 + Khoi 6 + 8x1 Mux + Khoi 7)
-- Project  : TinyMobileFaceNet-S2D Accelerator (Full-INT8, 18 tang)
-- Target   : AMD Spartan-7 XC7S25CSGA225-1 @ 100 MHz (LSI Design Contest Class 2)
-- Standard : VHDL-2008 / tuong thich VHDL-93 (pure ASCII, ieee.numeric_std)
--
-- Muc dich:
--   1. Ghep 3 khoi tinh toan da hoan thien + 8x1 Mux (Lane) dung Datapath V2:
--        - u_data_router : Khoi 5 (data_router)     ->  0 DSP48E1 (~40 LUT, 6 FF)
--        - u_pe_array    : Khoi 6 (pe_array_8dsp)   ->  8 DSP48E1 (MREG + PREG)
--        - 8x1 Mux Lane  : chon PREG_out(lane_in)   ->  0 DSP48E1 (~50 LUT)
--        - u_post_proc   : Khoi 7 (post_proc_2dsp)  ->  2 DSP48E1 (DSP#9 + DSP#10)
--      => Tong DSP48E1 ky vong tren Vivado = 10 / 80 (12.5%)!
--   2. Tong hop Out-of-Context (-mode out_of_context) tren Vivado de kiem chung
--      du 10 DSP48E1, dong goi MREG/CREG/PREG, 0 Latch va dat timing 100 MHz
--      truoc khi code tiep Khoi 8 (AGU) & Khoi 10 (Controller).
--   3. Co the tai su dung truc tiep trong tmfn_top.vhd sau nay.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.layer_config_pkg.all;

entity tmfn_compute_subsys_top is
  port (
    CLK       : in  std_logic;
    RST_sync  : in  std_logic;

    -- Tin hieu dieu khien tu tmfn_controller (FSM V2)
    Pipe_clr  : in  std_logic;
    AGU_en    : in  std_logic;
    PE_clr    : in  std_logic;
    PE_en     : in  std_logic;
    Post_en   : in  std_logic;
    Pipe_en   : in  std_logic;

    -- Tin hieu dieu khien & cau hinh tang tu AGU / Layer_Config_ROM
    is_pad_0  : in  std_logic;
    sub_ic_0  : in  std_logic_vector(2 downto 0);
    pe_mode   : in  std_logic;
    has_prelu : in  std_logic;
    has_res   : in  std_logic;
    res_sel   : in  std_logic;
    lane_in   : in  std_logic_vector(2 downto 0);

    -- Du lieu ngo vao tu phan he bo nho (BRAM)
    Act_64b   : in  std_logic_vector(63 downto 0);
    Wgt_64b   : in  std_logic_vector(63 downto 0);
    Bias_32b  : in  std_logic_vector(31 downto 0);
    M_32b     : in  std_logic_vector(31 downto 0);
    Alpha_8b  : in  std_logic_vector(7 downto 0);
    Skip_64b  : in  std_logic_vector(63 downto 0);

    -- Ngo ra tang P4 cap vao Out_Pack_Reg (Khoi 9a)
    q_out     : out std_logic_vector(7 downto 0);
    lane_d3   : out std_logic_vector(2 downto 0);
    v_p3      : out std_logic
  );
end entity tmfn_compute_subsys_top;

architecture rtl of tmfn_compute_subsys_top is

  signal a_vec_s    : i8_vec8_t;
  signal v_m2_s     : std_logic;
  signal preg_out_s : s32_vec8_t;
  signal acc_mux_s  : signed(31 downto 0);

begin

  -- Khoi 5: Data Router Mux & Pipe_Delay_Reg (Tang M2)
  u_data_router : entity work.data_router
    port map (
      CLK      => CLK,
      RST_sync => RST_sync,
      Pipe_clr => Pipe_clr,
      Act_64b  => Act_64b,
      AGU_en   => AGU_en,
      is_pad_0 => is_pad_0,
      sub_ic_0 => sub_ic_0,
      pe_mode  => pe_mode,
      a_vec    => a_vec_s,
      v_m2     => v_m2_s
    );

  -- Khoi 6: Mang MAC 3 tang - 8 DSP48E1 (MREG + PREG)
  u_pe_array : entity work.pe_array_8dsp
    port map (
      CLK      => CLK,
      RST_sync => RST_sync,
      PE_clr   => PE_clr,
      PE_en    => PE_en,
      v_m2     => v_m2_s,
      a_vec    => a_vec_s,
      Wgt_64b  => Wgt_64b,
      PREG_out => preg_out_s
    );

  -- 8x1 Mux (Lane) theo dung Datapath V2 chuan: chon PREG_out(lane_in)
  acc_mux_s <= preg_out_s(to_integer(unsigned(lane_in)));

  -- Khoi 7: Hau xu ly Pipeline 5 tang Bit-Exact - 2 DSP48E1 (DSP#9 + DSP#10)
  u_post_proc : entity work.post_proc_2dsp
    port map (
      CLK       => CLK,
      RST_sync  => RST_sync,
      Pipe_clr  => Pipe_clr,
      Post_en   => Post_en,
      Pipe_en   => Pipe_en,
      has_prelu => has_prelu,
      has_res   => has_res,
      res_sel   => res_sel,
      acc_in    => acc_mux_s,
      lane_in   => lane_in,
      Bias_32b  => Bias_32b,
      M_32b     => M_32b,
      Alpha_8b  => Alpha_8b,
      Skip_64b  => Skip_64b,
      q_out     => q_out,
      lane_d3   => lane_d3,
      v_p3      => v_p3
    );

end architecture rtl;
