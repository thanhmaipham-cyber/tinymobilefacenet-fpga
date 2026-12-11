library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ping_pong_bram is
  generic (
    DATA_W : positive := 64;
    ADDR_W : positive := 11
  );
  port (
    CLK         : in  std_logic;
    RST_sync    : in  std_logic;
    Bank_clr    : in  std_logic;
    Bank_tgl    : in  std_logic;
    Bank_sel_o  : out std_logic;
    Img_sel     : in  std_logic;
    Img_Valid_i : in  std_logic;
    img_wr_clr  : in  std_logic;
    Out_we      : in  std_logic;
    wr_addr     : in  std_logic_vector(ADDR_W-1 downto 0);
    wr_data     : in  std_logic_vector(DATA_W-1 downto 0);
    rd_addr     : in  std_logic_vector(ADDR_W-1 downto 0);
    Act_64b     : out std_logic_vector(DATA_W-1 downto 0)
  );
end entity ping_pong_bram;

architecture rtl of ping_pong_bram is

  constant DEPTH : natural := 2**ADDR_W;

  type ram_t is array (0 to DEPTH-1) of std_logic_vector(DATA_W-1 downto 0);

  signal bank_a : ram_t := (others => (others => '0'));
  signal bank_b : ram_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of bank_a : signal is "block";
  attribute ram_style of bank_b : signal is "block";

  signal bank_sel_r : std_logic := '0';

  signal img_wr_ptr : unsigned(ADDR_W downto 0) := (others => '0');
  signal img_wr_en  : std_logic;

  signal a_we      : std_logic;
  signal a_re      : std_logic;
  signal a_wr_addr : std_logic_vector(ADDR_W-1 downto 0);

  signal b_we      : std_logic;
  signal b_re      : std_logic;

  signal q_a   : std_logic_vector(DATA_W-1 downto 0) := (others => '0');
  signal q_b   : std_logic_vector(DATA_W-1 downto 0) := (others => '0');
  signal sel_d : std_logic := '0';

begin

  p_bank_sel : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Bank_clr = '1' then
        bank_sel_r <= '0';
      elsif Bank_tgl = '1' then
        bank_sel_r <= not bank_sel_r;
      end if;
    end if;
  end process p_bank_sel;

  Bank_sel_o <= bank_sel_r;

  img_wr_en <= Img_sel and Img_Valid_i and (not img_wr_ptr(ADDR_W))
               and (not img_wr_clr) and (not RST_sync);

  p_img_ptr : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or img_wr_clr = '1' then
        img_wr_ptr <= (others => '0');
      elsif img_wr_en = '1' then
        img_wr_ptr <= img_wr_ptr + 1;
      end if;
    end if;
  end process p_img_ptr;

  a_we      <= '0'       when RST_sync = '1' else
               img_wr_en when Img_sel  = '1' else
               (Out_we and bank_sel_r);

  a_wr_addr <= std_logic_vector(img_wr_ptr(ADDR_W-1 downto 0)) when Img_sel = '1' else
               wr_addr;

  a_re      <= (not Img_sel) and (not bank_sel_r);

  b_we      <= '0' when RST_sync = '1' else
               (Out_we and (not bank_sel_r) and (not Img_sel));

  b_re      <= (not Img_sel) and bank_sel_r;

  p_bank_a : process (CLK)
  begin
    if rising_edge(CLK) then
      if a_we = '1' then
        bank_a(to_integer(unsigned(a_wr_addr))) <= wr_data;
      end if;
      if a_re = '1' then
        q_a <= bank_a(to_integer(unsigned(rd_addr)));
      end if;
    end if;
  end process p_bank_a;

  p_bank_b : process (CLK)
  begin
    if rising_edge(CLK) then
      if b_we = '1' then
        bank_b(to_integer(unsigned(wr_addr))) <= wr_data;
      end if;
      if b_re = '1' then
        q_b <= bank_b(to_integer(unsigned(rd_addr)));
      end if;
    end if;
  end process p_bank_b;

  p_sel : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' then
        sel_d <= '0';
      else
        sel_d <= bank_sel_r;
      end if;
    end if;
  end process p_sel;

  Act_64b <= q_b when sel_d = '1' else q_a;

end architecture rtl;
