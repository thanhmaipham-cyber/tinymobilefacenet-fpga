library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity weight_buffer is
  generic (
    DATA_W : positive := 64;
    ADDR_W : positive := 12
  );
  port (
    CLK         : in  std_logic;
    RST_sync    : in  std_logic;
    w_wr_clr    : in  std_logic;
    Wgt_Data_i  : in  std_logic_vector(DATA_W-1 downto 0);
    Wgt_Valid_i : in  std_logic;
    w_addr      : in  std_logic_vector(ADDR_W-1 downto 0);
    Wgt_64b     : out std_logic_vector(DATA_W-1 downto 0)
  );
end entity weight_buffer;

architecture rtl of weight_buffer is

  constant DEPTH : natural := 2**ADDR_W;

  type ram_t is array (0 to DEPTH-1) of std_logic_vector(DATA_W-1 downto 0);

  signal wgt_ram : ram_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of wgt_ram : signal is "block";

  signal w_wr_ptr : unsigned(ADDR_W downto 0) := (others => '0');
  signal wr_en    : std_logic;
  signal rd_en    : std_logic;

  signal q_wgt : std_logic_vector(DATA_W-1 downto 0) := (others => '0');

begin

  wr_en <= Wgt_Valid_i and (not w_wr_ptr(ADDR_W))
           and (not w_wr_clr) and (not RST_sync);

  rd_en <= not wr_en;

  p_wr_ptr : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or w_wr_clr = '1' then
        w_wr_ptr <= (others => '0');
      elsif wr_en = '1' then
        w_wr_ptr <= w_wr_ptr + 1;
      end if;
    end if;
  end process p_wr_ptr;

  p_wgt_ram : process (CLK)
  begin
    if rising_edge(CLK) then
      if wr_en = '1' then
        wgt_ram(to_integer(w_wr_ptr(ADDR_W-1 downto 0))) <= Wgt_Data_i;
      end if;
      if rd_en = '1' then
        q_wgt <= wgt_ram(to_integer(unsigned(w_addr)));
      end if;
    end if;
  end process p_wgt_ram;

  Wgt_64b <= q_wgt;

end architecture rtl;
