library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.layer_config_pkg.all;

entity pe_array_8dsp is
  port (
    CLK      : in  std_logic;
    RST_sync : in  std_logic;
    PE_clr   : in  std_logic;
    PE_en    : in  std_logic;
    v_m2     : in  std_logic;
    a_vec    : in  i8_vec8_t;
    Wgt_64b  : in  std_logic_vector(63 downto 0);
    PREG_out : out s32_vec8_t
  );
end entity pe_array_8dsp;

architecture rtl of pe_array_8dsp is

  type mreg_arr_t is array (0 to 7) of signed(15 downto 0);
  type preg_arr_t is array (0 to 7) of signed(47 downto 0);

  signal w_vec : i8_vec8_t;
  signal mreg  : mreg_arr_t := (others => (others => '0'));
  signal preg  : preg_arr_t := (others => (others => '0'));

  attribute use_dsp : string;
  attribute use_dsp of mreg : signal is "yes";
  attribute use_dsp of preg : signal is "yes";

begin

  gen_w_unpack : for k in 0 to 7 generate
    w_vec(k) <= signed(Wgt_64b(8*k + 7 downto 8*k));
  end generate gen_w_unpack;

  gen_pe : for k in 0 to 7 generate
    p_mac : process (CLK)
    begin
      if rising_edge(CLK) then
        mreg(k) <= a_vec(k) * w_vec(k);

        if RST_sync = '1' or PE_clr = '1' then
          preg(k) <= (others => '0');
        elsif PE_en = '1' and v_m2 = '1' then
          preg(k) <= preg(k) + resize(mreg(k), 48);
        end if;
      end if;
    end process p_mac;

    PREG_out(k) <= preg(k)(31 downto 0);
  end generate gen_pe;

end architecture rtl;
