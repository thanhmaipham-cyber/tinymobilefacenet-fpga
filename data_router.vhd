library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.layer_config_pkg.all;

entity data_router is
  port (
    CLK      : in  std_logic;
    RST_sync : in  std_logic;
    Pipe_clr : in  std_logic;
    Act_64b  : in  std_logic_vector(63 downto 0);
    AGU_en   : in  std_logic;
    is_pad_0 : in  std_logic;
    sub_ic_0 : in  std_logic_vector(2 downto 0);
    pe_mode  : in  std_logic;
    a_vec    : out i8_vec8_t;
    v_m2     : out std_logic
  );
end entity data_router;

architecture rtl of data_router is

  signal is_pad_d1 : std_logic                    := '0';
  signal sub_ic_d1 : std_logic_vector(2 downto 0) := (others => '0');
  signal v_m1      : std_logic                    := '0';

  signal v_m2_r    : std_logic                    := '0';

begin

  p_delay : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Pipe_clr = '1' then
        is_pad_d1 <= '0';
        sub_ic_d1 <= (others => '0');
        v_m1      <= '0';
        v_m2_r    <= '0';
      else
        is_pad_d1 <= is_pad_0;
        sub_ic_d1 <= sub_ic_0;
        v_m1      <= AGU_en;
        v_m2_r    <= v_m1;
      end if;
    end if;
  end process p_delay;

  v_m2 <= v_m2_r;

  p_router : process (Act_64b, is_pad_d1, sub_ic_d1, pe_mode)
    variable sel_idx  : natural range 0 to 7;
    variable b_bcast  : signed(7 downto 0);
  begin
    sel_idx := to_integer(unsigned(sub_ic_d1));
    b_bcast := signed(Act_64b(8*sel_idx + 7 downto 8*sel_idx));

    for k in 0 to 7 loop
      if is_pad_d1 = '1' then
        a_vec(k) <= to_signed(0, 8);
      elsif pe_mode = '0' then
        a_vec(k) <= b_bcast;
      else
        a_vec(k) <= signed(Act_64b(8*k + 7 downto 8*k));
      end if;
    end loop;
  end process p_router;

end architecture rtl;
