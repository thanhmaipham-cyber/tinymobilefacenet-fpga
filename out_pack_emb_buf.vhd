library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity out_pack_emb_buf is
  generic (
    DATA_W : positive := 64;
    EMB_AW : positive := 4
  );
  port (
    CLK        : in  std_logic;
    RST_sync   : in  std_logic;
    v_p3       : in  std_logic;
    q_out      : in  std_logic_vector(7 downto 0);
    lane_d3    : in  std_logic_vector(2 downto 0);
    Emb_we     : in  std_logic;
    ocg_in     : in  std_logic_vector(EMB_AW-1 downto 0);
    Emb_Addr_i : in  std_logic_vector(EMB_AW-1 downto 0);
    Pack_64b   : out std_logic_vector(DATA_W-1 downto 0);
    Emb_o      : out std_logic_vector(DATA_W-1 downto 0)
  );
end entity out_pack_emb_buf;

architecture rtl of out_pack_emb_buf is

  constant EMB_DEPTH : natural := 2**EMB_AW;

  signal pack_reg : std_logic_vector(DATA_W-1 downto 0) := (others => '0');

  type emb_ram_t is array (0 to EMB_DEPTH-1) of std_logic_vector(DATA_W-1 downto 0);
  signal emb_buf : emb_ram_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of emb_buf : signal is "distributed";

  signal emb_wr_en : std_logic;

begin

  p_pack : process (CLK)
    variable idx : natural range 0 to 7;
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' then
        pack_reg <= (others => '0');
      elsif v_p3 = '1' then
        idx := to_integer(unsigned(lane_d3));
        pack_reg(8*idx + 7 downto 8*idx) <= q_out;
      end if;
    end if;
  end process p_pack;

  Pack_64b <= pack_reg;

  emb_wr_en <= Emb_we and (not RST_sync);

  p_emb_wr : process (CLK)
  begin
    if rising_edge(CLK) then
      if emb_wr_en = '1' then
        emb_buf(to_integer(unsigned(ocg_in))) <= pack_reg;
      end if;
    end if;
  end process p_emb_wr;

  Emb_o <= emb_buf(to_integer(unsigned(Emb_Addr_i)));

end architecture rtl;
