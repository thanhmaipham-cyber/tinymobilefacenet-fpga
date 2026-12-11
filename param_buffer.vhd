library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity param_buffer is
  generic (
    DATA_W : positive := 72;
    ADDR_W : positive := 8
  );
  port (
    CLK         : in  std_logic;
    RST_sync    : in  std_logic;
    p_wr_clr    : in  std_logic;
    Prm_Data_i  : in  std_logic_vector(DATA_W-1 downto 0);
    Prm_Valid_i : in  std_logic;
    prm_addr    : in  std_logic_vector(ADDR_W-1 downto 0);
    Bias_32b    : out std_logic_vector(31 downto 0);
    M_32b       : out std_logic_vector(31 downto 0);
    Alpha_8b    : out std_logic_vector(7 downto 0)
  );
end entity param_buffer;

architecture rtl of param_buffer is

  constant RAM_DEPTH : natural := 512;

  type ram_t is array (0 to RAM_DEPTH-1) of std_logic_vector(DATA_W-1 downto 0);

  signal prm_ram : ram_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of prm_ram : signal is "block";

  signal p_wr_ptr : unsigned(ADDR_W downto 0) := (others => '0');
  signal wr_en    : std_logic;
  signal rd_en    : std_logic;

  signal wr_idx : unsigned(ADDR_W downto 0);
  signal rd_idx : unsigned(ADDR_W downto 0);

  signal q_prm : std_logic_vector(DATA_W-1 downto 0) := (others => '0');

begin

  wr_en <= Prm_Valid_i and (not p_wr_ptr(ADDR_W))
           and (not p_wr_clr) and (not RST_sync);

  rd_en <= not wr_en;

  p_wr_cnt : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or p_wr_clr = '1' then
        p_wr_ptr <= (others => '0');
      elsif wr_en = '1' then
        p_wr_ptr <= p_wr_ptr + 1;
      end if;
    end if;
  end process p_wr_cnt;

  wr_idx <= '0' & p_wr_ptr(ADDR_W-1 downto 0);
  rd_idx <= '0' & unsigned(prm_addr);

  p_prm_ram : process (CLK)
  begin
    if rising_edge(CLK) then
      if wr_en = '1' then
        prm_ram(to_integer(wr_idx)) <= Prm_Data_i;
      end if;
      if rd_en = '1' then
        q_prm <= prm_ram(to_integer(rd_idx));
      end if;
    end if;
  end process p_prm_ram;

  Bias_32b <= q_prm(71 downto 40);
  M_32b    <= q_prm(39 downto 8);
  Alpha_8b <= q_prm(7 downto 0);

end architecture rtl;
