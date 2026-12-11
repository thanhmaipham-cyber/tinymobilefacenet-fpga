library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.layer_config_pkg.all;

entity post_proc_2dsp is
  port (
    CLK       : in  std_logic;
    RST_sync  : in  std_logic;
    Pipe_clr  : in  std_logic;
    Post_en   : in  std_logic;
    Pipe_en   : in  std_logic;
    has_prelu : in  std_logic;
    has_res   : in  std_logic;
    res_sel   : in  std_logic;
    acc_in    : in  signed(31 downto 0);
    lane_in   : in  std_logic_vector(2 downto 0);
    Bias_32b  : in  std_logic_vector(31 downto 0);
    M_32b     : in  std_logic_vector(31 downto 0);
    Alpha_8b  : in  std_logic_vector(7 downto 0);
    Skip_64b  : in  std_logic_vector(63 downto 0);
    q_out     : out std_logic_vector(7 downto 0);
    lane_d3   : out std_logic_vector(2 downto 0);
    v_p3      : out std_logic
  );
end entity post_proc_2dsp;

architecture rtl of post_proc_2dsp is

  signal acc_r   : signed(24 downto 0)          := (others => '0');
  signal lane_d1 : std_logic_vector(2 downto 0) := (others => '0');
  signal v_p1    : std_logic                    := '0';

  signal prod_9       : signed(47 downto 0)          := (others => '0');
  signal skip_term_r2 : signed(23 downto 0)          := (others => '0');
  signal alpha_d2     : signed(7 downto 0)           := (others => '0');
  signal lane_d2      : std_logic_vector(2 downto 0) := (others => '0');
  signal v_p2         : std_logic                    := '0';

  signal mreg_10    : signed(36 downto 0)          := (others => '0');
  signal creg_10    : signed(47 downto 0)          := (others => '0');
  signal lane_d3_m  : std_logic_vector(2 downto 0) := (others => '0');
  signal v_p3a      : std_logic                    := '0';

  signal preg_10    : signed(47 downto 0)          := (others => '0');
  signal lane_d4    : std_logic_vector(2 downto 0) := (others => '0');
  signal v_p4       : std_logic                    := '0';

  signal p3a_rnd_off  : signed(36 downto 0);
  signal p3a_rnd_sum  : signed(36 downto 0);
  signal p4_rnd_off   : signed(24 downto 0);
  signal p4_rnd_sum   : signed(24 downto 0);

  attribute use_dsp : string;
  attribute use_dsp of prod_9       : signal is "yes";
  attribute use_dsp of mreg_10      : signal is "yes";
  attribute use_dsp of preg_10      : signal is "yes";
  attribute use_dsp of skip_term_r2 : signal is "no";
  attribute use_dsp of p3a_rnd_sum  : signal is "no";
  attribute use_dsp of p4_rnd_sum   : signal is "no";

begin

  p_stage_p1 : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Pipe_clr = '1' then
        v_p1 <= '0';
      elsif Pipe_en = '1' then
        v_p1 <= Post_en;
      end if;

      if Pipe_en = '1' then
        acc_r   <= acc_in(24 downto 0);
        lane_d1 <= lane_in;
      end if;
    end if;
  end process p_stage_p1;

  p_stage_p2_dsp9 : process (CLK)
    variable bias_25 : signed(24 downto 0);
    variable acc_b   : signed(24 downto 0);
    variable m_18    : signed(17 downto 0);
  begin
    if rising_edge(CLK) then
      if Pipe_en = '1' then
        bias_25 := signed(Bias_32b(24 downto 0));
        acc_b   := acc_r + bias_25;
        m_18    := signed(M_32b(17 downto 0));
        prod_9  <= resize(acc_b * m_18, 48);
      end if;
    end if;
  end process p_stage_p2_dsp9;

  p_stage_p2_lut : process (CLK)
    variable idx_l  : natural range 0 to 7;
    variable x_skip : signed(7 downto 0);
    variable m_skip : signed(15 downto 0);
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Pipe_clr = '1' then
        v_p2 <= '0';
      elsif Pipe_en = '1' then
        v_p2 <= v_p1;
      end if;

      if Pipe_en = '1' then
        idx_l  := to_integer(unsigned(lane_d1));
        x_skip := signed(Skip_64b(8*idx_l + 7 downto 8*idx_l));
        if res_sel = '1' then
          m_skip := RES_S4_M_SKIP_C(15 downto 0);
        else
          m_skip := RES_S2_M_SKIP_C(15 downto 0);
        end if;
        skip_term_r2 <= x_skip * m_skip;
        alpha_d2     <= signed(Alpha_8b);
        lane_d2      <= lane_d1;
      end if;
    end if;
  end process p_stage_p2_lut;

  p3a_rnd_off <= to_signed(32768, 37) when prod_9(35) = '0' else to_signed(32767, 37);
  p3a_rnd_sum <= resize(prod_9(35 downto 0), 37) + p3a_rnd_off;

  p_stage_p3a_dsp10 : process (CLK)
    variable y_req_19  : signed(18 downto 0);
    variable x_br      : signed(7 downto 0);
    variable dsp10_a   : signed(18 downto 0);
    variable dsp10_b   : signed(17 downto 0);
  begin
    if rising_edge(CLK) then
      if Pipe_en = '1' then
        y_req_19 := p3a_rnd_sum(34 downto 16);

        if has_res = '1' then
          x_br    := clamp_int8_sym(y_req_19);
          dsp10_a := resize(x_br, 19);
          if res_sel = '1' then
            dsp10_b := RES_S4_M_BRANCH_C;
          else
            dsp10_b := RES_S2_M_BRANCH_C;
          end if;
          creg_10 <= resize(skip_term_r2, 48);
        elsif has_prelu = '1' and y_req_19(18) = '1' then
          dsp10_a := y_req_19;
          dsp10_b := resize(alpha_d2, 18);
          creg_10 <= (others => '0');
        else
          dsp10_a := y_req_19;
          dsp10_b := to_signed(128, 18);
          creg_10 <= (others => '0');
        end if;

        mreg_10 <= dsp10_a * dsp10_b;
      end if;
    end if;
  end process p_stage_p3a_dsp10;

  p_stage_p3a_ctrl : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Pipe_clr = '1' then
        v_p3a <= '0';
      elsif Pipe_en = '1' then
        v_p3a <= v_p2;
      end if;

      if Pipe_en = '1' then
        lane_d3_m <= lane_d2;
      end if;
    end if;
  end process p_stage_p3a_ctrl;

  p_stage_p3b_dsp10 : process (CLK)
  begin
    if rising_edge(CLK) then
      if Pipe_en = '1' then
        preg_10 <= resize(mreg_10, 48) + creg_10;
      end if;
    end if;
  end process p_stage_p3b_dsp10;

  p_stage_p3b_ctrl : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Pipe_clr = '1' then
        v_p4 <= '0';
      elsif Pipe_en = '1' then
        v_p4 <= v_p3a;
      end if;

      if Pipe_en = '1' then
        lane_d4 <= lane_d3_m;
      end if;
    end if;
  end process p_stage_p3b_ctrl;

  p4_rnd_off <= to_signed(16384, 25) when preg_10(23) = '0' else to_signed(16383, 25);
  p4_rnd_sum <= resize(preg_10(23 downto 0), 25) + p4_rnd_off;

  p_stage_p4 : process (preg_10, p4_rnd_sum, has_res)
    variable res_rnd   : signed(9 downto 0);
    variable nonres_sh : signed(26 downto 0);
  begin
    if has_res = '1' then
      res_rnd := p4_rnd_sum(24 downto 15);
      q_out   <= std_logic_vector(clamp_int8_sym(res_rnd));
    else
      nonres_sh := shift_right(preg_10(26 downto 0), 7);
      q_out     <= std_logic_vector(clamp_int8_sym(nonres_sh));
    end if;
  end process p_stage_p4;

  lane_d3 <= lane_d4;
  v_p3    <= v_p4;

end architecture rtl;
