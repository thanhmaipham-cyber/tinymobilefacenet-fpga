library ieee;
use ieee.std_logic_1164.all;

entity tmfn_controller is
  port (
    CLK          : in  std_logic;
    Ext_RST_i    : in  std_logic;
    Start_i      : in  std_logic;
    Load_Done_i  : in  std_logic;
    Mac_done     : in  std_logic;
    Flush2_done  : in  std_logic;
    Post_done    : in  std_logic;
    Flush3_done  : in  std_logic;
    Layer_done   : in  std_logic;
    Net_done     : in  std_logic;
    Save_skip_i  : in  std_logic;
    Is_L18_i     : in  std_logic;
    Load_Req_o   : out std_logic;
    Done_o       : out std_logic;
    RST_sync_o   : out std_logic;
    Img_sel      : out std_logic;
    Reg_clr      : out std_logic;
    Pipe_clr     : out std_logic;
    Layer_clr    : out std_logic;
    Bank_clr     : out std_logic;
    Cfg_ld       : out std_logic;
    Coord_clr    : out std_logic;
    PE_clr       : out std_logic;
    Step_clr     : out std_logic;
    Lane_clr     : out std_logic;
    Flush_clr    : out std_logic;
    AGU_en       : out std_logic;
    PE_en        : out std_logic;
    Step_inc     : out std_logic;
    Flush_inc    : out std_logic;
    Post_en      : out std_logic;
    Pipe_en      : out std_logic;
    Lane_inc     : out std_logic;
    Out_we       : out std_logic;
    Coord_inc    : out std_logic;
    Skip_we      : out std_logic;
    Emb_we       : out std_logic;
    Bank_tgl     : out std_logic;
    Layer_inc    : out std_logic;
    State_o      : out std_logic_vector(3 downto 0)
  );
end entity tmfn_controller;

architecture rtl of tmfn_controller is

  constant S_RESET      : std_logic_vector(3 downto 0) := "0000";
  constant S_WAIT_START : std_logic_vector(3 downto 0) := "0001";
  constant S_INIT_NET   : std_logic_vector(3 downto 0) := "0010";
  constant S_LOAD_CFG   : std_logic_vector(3 downto 0) := "0011";
  constant S_WAIT_LOAD  : std_logic_vector(3 downto 0) := "0100";
  constant S_CLR_ACC    : std_logic_vector(3 downto 0) := "0101";
  constant S_MAC_RUN    : std_logic_vector(3 downto 0) := "0110";
  constant S_MAC_FLUSH  : std_logic_vector(3 downto 0) := "0111";
  constant S_POST_RUN   : std_logic_vector(3 downto 0) := "1000";
  constant S_POST_FLUSH : std_logic_vector(3 downto 0) := "1001";
  constant S_WRITE_OUT  : std_logic_vector(3 downto 0) := "1010";
  constant S_CHK_LAYER  : std_logic_vector(3 downto 0) := "1011";
  constant S_SWAP_BANK  : std_logic_vector(3 downto 0) := "1100";
  constant S_CHK_ALL    : std_logic_vector(3 downto 0) := "1101";
  constant S_DONE       : std_logic_vector(3 downto 0) := "1110";
  constant S_WAIT_DROP  : std_logic_vector(3 downto 0) := "1111";

  signal state_r    : std_logic_vector(3 downto 0) := S_RESET;
  signal next_state : std_logic_vector(3 downto 0);

  attribute fsm_encoding : string;
  attribute fsm_encoding of state_r : signal is "none";

  signal rst_ff   : std_logic_vector(1 downto 0) := "11";
  signal start_ff : std_logic_vector(1 downto 0) := "00";
  signal ld_ff    : std_logic_vector(1 downto 0) := "00";
  signal ld_d     : std_logic                    := '0';

  attribute ASYNC_REG : string;
  attribute ASYNC_REG of rst_ff   : signal is "TRUE";
  attribute ASYNC_REG of start_ff : signal is "TRUE";
  attribute ASYNC_REG of ld_ff    : signal is "TRUE";

  signal rst_sync       : std_logic;
  signal start_sync     : std_logic;
  signal load_done_rise : std_logic;

  signal load_req_r : std_logic := '0';
  signal done_r     : std_logic := '0';

begin

  rst_sync       <= rst_ff(1);
  start_sync     <= start_ff(1);
  load_done_rise <= ld_ff(1) and (not ld_d);

  RST_sync_o <= rst_sync;
  Load_Req_o <= load_req_r;
  Done_o     <= done_r;
  State_o    <= state_r;

  p_seq : process (CLK)
  begin
    if rising_edge(CLK) then
      rst_ff   <= rst_ff(0)   & Ext_RST_i;
      start_ff <= start_ff(0) & Start_i;
      ld_ff    <= ld_ff(0)    & Load_Done_i;
      ld_d     <= ld_ff(1);

      if rst_sync = '1' then
        state_r    <= S_RESET;
        load_req_r <= '0';
        done_r     <= '0';
      else
        state_r <= next_state;

        if next_state = S_WAIT_LOAD then
          load_req_r <= '1';
        else
          load_req_r <= '0';
        end if;

        if next_state = S_DONE or next_state = S_WAIT_DROP then
          done_r <= '1';
        else
          done_r <= '0';
        end if;
      end if;
    end if;
  end process p_seq;

  p_fsm : process (state_r, start_sync, load_done_rise,
                   Mac_done, Flush2_done, Post_done, Flush3_done,
                   Layer_done, Net_done, Save_skip_i, Is_L18_i)
  begin
    next_state <= state_r;
    Img_sel    <= '0';
    Reg_clr    <= '0';
    Pipe_clr   <= '0';
    Layer_clr  <= '0';
    Bank_clr   <= '0';
    Cfg_ld     <= '0';
    Coord_clr  <= '0';
    PE_clr     <= '0';
    Step_clr   <= '0';
    Lane_clr   <= '0';
    Flush_clr  <= '0';
    AGU_en     <= '0';
    PE_en      <= '0';
    Step_inc   <= '0';
    Flush_inc  <= '0';
    Post_en    <= '0';
    Pipe_en    <= '0';
    Lane_inc   <= '0';
    Out_we     <= '0';
    Coord_inc  <= '0';
    Skip_we    <= '0';
    Emb_we     <= '0';
    Bank_tgl   <= '0';
    Layer_inc  <= '0';

    case state_r is
      when S_RESET =>
        Reg_clr    <= '1';
        Pipe_clr   <= '1';
        next_state <= S_WAIT_START;

      when S_WAIT_START =>
        Img_sel <= '1';
        if start_sync = '1' then
          next_state <= S_INIT_NET;
        end if;

      when S_INIT_NET =>
        Layer_clr  <= '1';
        Bank_clr   <= '1';
        next_state <= S_LOAD_CFG;

      when S_LOAD_CFG =>
        Cfg_ld     <= '1';
        Coord_clr  <= '1';
        next_state <= S_WAIT_LOAD;

      when S_WAIT_LOAD =>
        if load_done_rise = '1' then
          next_state <= S_CLR_ACC;
        end if;

      when S_CLR_ACC =>
        PE_clr     <= '1';
        Step_clr   <= '1';
        Lane_clr   <= '1';
        Flush_clr  <= '1';
        next_state <= S_MAC_RUN;

      when S_MAC_RUN =>
        AGU_en    <= '1';
        PE_en     <= '1';
        Step_inc  <= '1';
        Flush_clr <= '1';
        if Mac_done = '1' then
          next_state <= S_MAC_FLUSH;
        end if;

      when S_MAC_FLUSH =>
        PE_en <= '1';
        if Flush2_done = '1' then
          Flush_clr  <= '1';
          next_state <= S_POST_RUN;
        else
          Flush_inc  <= '1';
        end if;

      when S_POST_RUN =>
        Post_en   <= '1';
        Pipe_en   <= '1';
        Lane_inc  <= '1';
        Flush_clr <= '1';
        if Post_done = '1' then
          next_state <= S_POST_FLUSH;
        end if;

      when S_POST_FLUSH =>
        Pipe_en <= '1';
        if Flush3_done = '1' then
          Flush_clr  <= '1';
          next_state <= S_WRITE_OUT;
        else
          Flush_inc  <= '1';
        end if;

      when S_WRITE_OUT =>
        Out_we     <= '1';
        Coord_inc  <= '1';
        Skip_we    <= Save_skip_i;
        Emb_we     <= Is_L18_i;
        next_state <= S_CHK_LAYER;

      when S_CHK_LAYER =>
        if Layer_done = '1' then
          next_state <= S_SWAP_BANK;
        else
          next_state <= S_CLR_ACC;
        end if;

      when S_SWAP_BANK =>
        Bank_tgl   <= '1';
        next_state <= S_CHK_ALL;

      when S_CHK_ALL =>
        if Net_done = '1' then
          next_state <= S_DONE;
        else
          Layer_inc  <= '1';
          next_state <= S_LOAD_CFG;
        end if;

      when S_DONE =>
        next_state <= S_WAIT_DROP;

      when S_WAIT_DROP =>
        if start_sync = '0' then
          next_state <= S_RESET;
        end if;

      when others =>
        next_state <= S_RESET;
    end case;
  end process p_fsm;

end architecture rtl;
