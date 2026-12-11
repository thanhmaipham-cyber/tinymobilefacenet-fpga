-------------------------------------------------------------------------------
-- File     : tmfn_top.vhd
-- Module   : Top Module TinyMobileFaceNet-S2D Accelerator (Full-INT8, 18 tang)
-- Standard : VHDL-2008 / tuong thich VHDL-93 (pure ASCII, ieee.numeric_std)
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tmfn_top is
  port (
    CLK         : in  std_logic;
    Ext_RST_i   : in  std_logic;
    Start_i     : in  std_logic;
    Load_Done_i : in  std_logic;

    -- Giao dien nap anh, trong so, tham so tu Host / Testbench
    Img_Data_i  : in  std_logic_vector(63 downto 0);
    Img_Valid_i : in  std_logic;
    Wgt_Data_i  : in  std_logic_vector(63 downto 0);
    Wgt_Valid_i : in  std_logic;
    Prm_Data_i  : in  std_logic_vector(71 downto 0);
    Prm_Valid_i : in  std_logic;

    -- Dia chi doc Embedding cuoi cung (L18)
    Emb_Addr_i  : in  std_logic_vector(3 downto 0);

    -- Tin hieu trang thai & ket qua ngo ra
    Load_Req_o  : out std_logic;
    Done_o      : out std_logic;
    RST_sync_o  : out std_logic;
    Bank_sel_o  : out std_logic;
    State_o     : out std_logic_vector(3 downto 0);
    Layer_Idx_o : out std_logic_vector(4 downto 0);
    Emb_o       : out std_logic_vector(63 downto 0)
  );
end entity tmfn_top;

architecture rtl of tmfn_top is

  -- Tin hieu dong bo & dieu khien tu tmfn_controller
  signal rst_sync_s    : std_logic := '1';
  signal img_sel_s     : std_logic := '0';
  signal reg_clr_s     : std_logic := '0';
  signal pipe_clr_s    : std_logic := '0';
  signal layer_clr_s   : std_logic := '0';
  signal bank_clr_s    : std_logic := '0';
  signal cfg_ld_s      : std_logic := '0';
  signal coord_clr_s   : std_logic := '0';
  signal pe_clr_s      : std_logic := '0';
  signal step_clr_s    : std_logic := '0';
  signal lane_clr_s    : std_logic := '0';
  signal flush_clr_s   : std_logic := '0';
  signal agu_en_s      : std_logic := '0';
  signal pe_en_s       : std_logic := '0';
  signal step_inc_s    : std_logic := '0';
  signal flush_inc_s   : std_logic := '0';
  signal post_en_s     : std_logic := '0';
  signal pipe_en_s     : std_logic := '0';
  signal lane_inc_s    : std_logic := '0';
  signal out_we_s      : std_logic := '0';
  signal coord_inc_s   : std_logic := '0';
  signal skip_we_s     : std_logic := '0';
  signal emb_we_s      : std_logic := '0';
  signal bank_tgl_s    : std_logic := '0';
  signal layer_inc_s   : std_logic := '0';

  -- Tin hieu trang thai & cau hinh tang tu tmfn_agu
  signal mac_done_s    : std_logic := '0';
  signal flush2_done_s : std_logic := '0';
  signal post_done_s   : std_logic := '0';
  signal flush3_done_s : std_logic := '0';
  signal layer_done_s  : std_logic := '0';
  signal net_done_s    : std_logic := '0';

  signal save_skip_s   : std_logic := '0';
  signal is_l18_s      : std_logic := '0';
  signal pe_mode_s     : std_logic := '0';
  signal has_prelu_s   : std_logic := '0';
  signal has_res_s     : std_logic := '0';
  signal res_sel_s     : std_logic := '0';

  -- Bus dia chi & lane giua AGU, Memory va Compute
  signal act_addr_s    : std_logic_vector(10 downto 0) := (others => '0');
  signal is_pad_0_s    : std_logic := '0';
  signal sub_ic_0_s    : std_logic_vector(2 downto 0)  := (others => '0');
  signal w_addr_s      : std_logic_vector(11 downto 0) := (others => '0');
  signal out_addr_s    : std_logic_vector(10 downto 0) := (others => '0');
  signal prm_addr_s    : std_logic_vector(7 downto 0)  := (others => '0');
  signal lane_s        : std_logic_vector(2 downto 0)  := (others => '0');
  signal ocg_in_s      : std_logic_vector(3 downto 0)  := (others => '0');

  -- Bus du lieu giua Memory va Compute
  signal act_64b_s     : std_logic_vector(63 downto 0) := (others => '0');
  signal wgt_64b_s     : std_logic_vector(63 downto 0) := (others => '0');
  signal bias_32b_s    : std_logic_vector(31 downto 0) := (others => '0');
  signal m_32b_s       : std_logic_vector(31 downto 0) := (others => '0');
  signal alpha_8b_s    : std_logic_vector(7 downto 0)  := (others => '0');
  signal skip_64b_s    : std_logic_vector(63 downto 0) := (others => '0');

  -- Tin hieu pipeline dau ra tu Compute -> Out_Pack_Reg (trong Mem Subsys)
  signal v_p3_s        : std_logic := '0';
  signal q_out_s       : std_logic_vector(7 downto 0) := (others => '0');
  signal lane_d3_s     : std_logic_vector(2 downto 0) := (others => '0');

begin

  RST_sync_o <= rst_sync_s;

  u_controller : entity work.tmfn_controller
    port map (
      CLK         => CLK,
      Ext_RST_i   => Ext_RST_i,
      Start_i     => Start_i,
      Load_Done_i => Load_Done_i,
      Mac_done    => mac_done_s,
      Flush2_done => flush2_done_s,
      Post_done   => post_done_s,
      Flush3_done => flush3_done_s,
      Layer_done  => layer_done_s,
      Net_done    => net_done_s,
      Save_skip_i => save_skip_s,
      Is_L18_i    => is_l18_s,
      Load_Req_o  => Load_Req_o,
      Done_o      => Done_o,
      RST_sync_o  => rst_sync_s,
      Img_sel     => img_sel_s,
      Reg_clr     => reg_clr_s,
      Pipe_clr    => pipe_clr_s,
      Layer_clr   => layer_clr_s,
      Bank_clr    => bank_clr_s,
      Cfg_ld      => cfg_ld_s,
      Coord_clr   => coord_clr_s,
      PE_clr      => pe_clr_s,
      Step_clr    => step_clr_s,
      Lane_clr    => lane_clr_s,
      Flush_clr   => flush_clr_s,
      AGU_en      => agu_en_s,
      PE_en       => pe_en_s,
      Step_inc    => step_inc_s,
      Flush_inc   => flush_inc_s,
      Post_en     => post_en_s,
      Pipe_en     => pipe_en_s,
      Lane_inc    => lane_inc_s,
      Out_we      => out_we_s,
      Coord_inc   => coord_inc_s,
      Skip_we     => skip_we_s,
      Emb_we      => emb_we_s,
      Bank_tgl    => bank_tgl_s,
      Layer_inc   => layer_inc_s,
      State_o     => State_o
    );

  u_agu : entity work.tmfn_agu
    port map (
      CLK         => CLK,
      RST_sync    => rst_sync_s,
      Reg_clr     => reg_clr_s,
      Layer_clr   => layer_clr_s,
      Layer_inc   => layer_inc_s,
      Cfg_ld      => cfg_ld_s,
      Coord_clr   => coord_clr_s,
      Coord_inc   => coord_inc_s,
      Step_clr    => step_clr_s,
      Step_inc    => step_inc_s,
      AGU_en      => agu_en_s,
      Lane_clr    => lane_clr_s,
      Lane_inc    => lane_inc_s,
      Flush_clr   => flush_clr_s,
      Flush_inc   => flush_inc_s,
      Mac_done    => mac_done_s,
      Flush2_done => flush2_done_s,
      Post_done   => post_done_s,
      Flush3_done => flush3_done_s,
      Layer_done  => layer_done_s,
      Net_done    => net_done_s,
      save_skip   => save_skip_s,
      is_L18      => is_l18_s,
      pe_mode     => pe_mode_s,
      has_prelu   => has_prelu_s,
      has_res     => has_res_s,
      res_sel     => res_sel_s,
      Layer_Idx_o => Layer_Idx_o,
      act_addr    => act_addr_s,
      is_pad_0    => is_pad_0_s,
      sub_ic_0    => sub_ic_0_s,
      w_addr      => w_addr_s,
      out_addr    => out_addr_s,
      skip_addr   => open,
      prm_addr    => prm_addr_s,
      lane        => lane_s,
      ocg_in      => ocg_in_s
    );

  u_mem_subsys : entity work.tmfn_mem_subsys_top
    port map (
      CLK         => CLK,
      RST_sync    => rst_sync_s,
      Img_Data_i  => Img_Data_i,
      Img_Valid_i => Img_Valid_i,
      Wgt_Data_i  => Wgt_Data_i,
      Wgt_Valid_i => Wgt_Valid_i,
      Prm_Data_i  => Prm_Data_i,
      Prm_Valid_i => Prm_Valid_i,
      Img_sel     => img_sel_s,
      Reg_clr     => reg_clr_s,
      Cfg_ld      => cfg_ld_s,
      Bank_clr    => bank_clr_s,
      Bank_tgl    => bank_tgl_s,
      Out_we      => out_we_s,
      Skip_we     => skip_we_s,
      Emb_we      => emb_we_s,
      act_addr    => act_addr_s,
      out_addr    => out_addr_s,
      w_addr      => w_addr_s,
      prm_addr    => prm_addr_s,
      ocg_in      => ocg_in_s,
      Emb_Addr_i  => Emb_Addr_i,
      v_p3        => v_p3_s,
      q_out       => q_out_s,
      lane_d3     => lane_d3_s,
      Act_64b     => act_64b_s,
      Wgt_64b     => wgt_64b_s,
      Bias_32b    => bias_32b_s,
      M_32b       => m_32b_s,
      Alpha_8b    => alpha_8b_s,
      Skip_64b    => skip_64b_s,
      Emb_o       => Emb_o,
      Bank_sel_o  => Bank_sel_o
    );

  u_compute_subsys : entity work.tmfn_compute_subsys_top
    port map (
      CLK       => CLK,
      RST_sync  => rst_sync_s,
      Pipe_clr  => pipe_clr_s,
      AGU_en    => agu_en_s,
      PE_clr    => pe_clr_s,
      PE_en     => pe_en_s,
      Post_en   => post_en_s,
      Pipe_en   => pipe_en_s,
      is_pad_0  => is_pad_0_s,
      sub_ic_0  => sub_ic_0_s,
      pe_mode   => pe_mode_s,
      has_prelu => has_prelu_s,
      has_res   => has_res_s,
      res_sel   => res_sel_s,
      lane_in   => lane_s,
      Act_64b   => act_64b_s,
      Wgt_64b   => wgt_64b_s,
      Bias_32b  => bias_32b_s,
      M_32b     => m_32b_s,
      Alpha_8b  => alpha_8b_s,
      Skip_64b  => skip_64b_s,
      q_out     => q_out_s,
      lane_d3   => lane_d3_s,
      v_p3      => v_p3_s
    );

end architecture rtl;
```[cite: 10, 11, 12, 13]

### Các bước áp dụng và kiểm tra `tmfn_top.vhd`

<Steps>
  <Step subtitle="Khoảng 2 phút" title="Lưu file tmfn_top.vhd vào thư mục dự án">
    Tạo file mới tên chính xác là `tmfn_top.vhd` trong thư mục chứa các file `.vhd` trên máy tính, dán đoạn code ở trên vào và lưu lại.
    *Kiểm chứng:* File `tmfn_top.vhd` nằm cùng cấp với `layer_config_pkg.vhd`, `tmfn_controller.vhd`, `tmfn_agu.vhd`, `tmfn_mem_subsys_top.vhd` và `tmfn_compute_subsys_top.vhd`[cite: 6, 10, 11, 12, 13].
  </Step>
  <Step subtitle="Khoảng 2 phút" title="Biên dịch đúng thứ tự file">
    Trong công cụ VHDL của bạn, biên dịch `layer_config_pkg.vhd` đầu tiên, rồi đến các module con và cuối cùng là `tmfn_top.vhd`[cite: 8, 10, 11, 12, 13].
    *Kiểm chứng:* Công cụ không báo lỗi thiếu package, sai tên cổng hoặc lệch độ rộng vector[cite: 8, 10, 11, 12, 13].
  </Step>
  <Step subtitle="Khoảng 2 phút" title="Tải tmfn_top.vhd lên GitHub">
    Quay lại giao diện repository `tinymobilefacenet-fpga` trên trình duyệt, bấm **Add file** > **Upload files**, chọn `tmfn_top.vhd` và bấm **Commit changes**[cite: 3].
    *Kiểm chứng:* Tên `tmfn_top.vhd` xuất hiện trong danh sách file của repository trên GitHub[cite: 3].
  </Step>
</Steps>

Nếu khi biên dịch `tmfn_top.vhd` hoặc nối với testbench gặp thông báo lỗi cụ thể, hãy chọn nhanh bên dưới hoặc dán dòng lỗi để mình sửa tiếp:

<ElicitationsGroup message="Bạn cần hỗ trợ tiếp ở điểm nào?">
  <Elicitation label="Báo lỗi khi biên dịch" query="Mình biên dịch tmfn_top.vhd bị báo lỗi, mình dán dòng lỗi để bạn sửa giúp nhé."/>
  <Elicitation label="Nối với testbench 18 tầng" query="Biên dịch tmfn_top.vhd xong rồi, hướng dẫn mình cách nối testbench và nạp file .mem chạy 18 tầng."/>
  <Elicitation label="Cách nạp Img/Wgt/Prm" query="Trong tmfn_top có các chân Img_Data_i, Wgt_Data_i, Prm_Data_i và Load_Done_i, mình cấp tín hiệu này thế nào?"/>
</ElicitationsGroup>
