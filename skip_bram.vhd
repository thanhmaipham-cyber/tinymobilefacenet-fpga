library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity skip_bram is
  generic (
    DATA_W : positive := 64;
    ADDR_W : positive := 9
  );
  port (
    CLK       : in  std_logic;
    RST_sync  : in  std_logic;
    Skip_we   : in  std_logic;
    skip_addr : in  std_logic_vector(ADDR_W-1 downto 0);
    Pack_64b  : in  std_logic_vector(DATA_W-1 downto 0);
    Skip_64b  : out std_logic_vector(DATA_W-1 downto 0)
  );
end entity skip_bram;

architecture rtl of skip_bram is

  constant DEPTH : natural := 2**ADDR_W;

  type ram_t is array (0 to DEPTH-1) of std_logic_vector(DATA_W-1 downto 0);

  signal skip_ram : ram_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of skip_ram : signal is "block";

  signal wr_en  : std_logic;
  signal rd_en  : std_logic;

  signal q_skip : std_logic_vector(DATA_W-1 downto 0) := (others => '0');

begin

  wr_en <= Skip_we and (not RST_sync);
  rd_en <= not wr_en;

  p_skip_ram : process (CLK)
  begin
    if rising_edge(CLK) then
      if wr_en = '1' then
        skip_ram(to_integer(unsigned(skip_addr))) <= Pack_64b;
      end if;
      if rd_en = '1' then
        q_skip <= skip_ram(to_integer(unsigned(skip_addr)));
      end if;
    end if;
  end process p_skip_ram;

  Skip_64b <= q_skip;

end architecture rtl;
