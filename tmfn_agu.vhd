library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.layer_config_pkg.all;

entity tmfn_agu is
  port (
    CLK         : in  std_logic;
    RST_sync    : in  std_logic;
    Reg_clr     : in  std_logic;
    Layer_clr   : in  std_logic;
    Layer_inc   : in  std_logic;
    Cfg_ld      : in  std_logic;
    Coord_clr   : in  std_logic;
    Coord_inc   : in  std_logic;
    Step_clr    : in  std_logic;
    Step_inc    : in  std_logic;
    AGU_en      : in  std_logic;
    Lane_clr    : in  std_logic;
    Lane_inc    : in  std_logic;
    Flush_clr   : in  std_logic;
    Flush_inc   : in  std_logic;
    Mac_done    : out std_logic;
    Flush2_done : out std_logic;
    Post_done   : out std_logic;
    Flush3_done : out std_logic;
    Layer_done  : out std_logic;
    Net_done    : out std_logic;
    save_skip   : out std_logic;
    is_L18      : out std_logic;
    pe_mode     : out std_logic;
    has_prelu   : out std_logic;
    has_res     : out std_logic;
    res_sel     : out std_logic;
    Layer_Idx_o : out std_logic_vector(4 downto 0);
    act_addr    : out std_logic_vector(10 downto 0);
    is_pad_0    : out std_logic;
    sub_ic_0    : out std_logic_vector(2 downto 0);
    w_addr      : out std_logic_vector(11 downto 0);
    out_addr    : out std_logic_vector(10 downto 0);
    skip_addr   : out std_logic_vector(8 downto 0);
    prm_addr    : out std_logic_vector(7 downto 0);
    lane        : out std_logic_vector(2 downto 0);
    ocg_in      : out std_logic_vector(3 downto 0)
  );
end entity tmfn_agu;

architecture rtl of tmfn_agu is

  signal layer_idx_r  : unsigned(4 downto 0)  := (others => '0');
  signal cfg_r        : layer_cfg_t           := LAYER_CFG_ZERO_C;

  signal oh_r         : unsigned(3 downto 0)  := (others => '0');
  signal ow_r         : unsigned(3 downto 0)  := (others => '0');
  signal ocg_r        : unsigned(4 downto 0)  := (others => '0');
  signal layer_done_r : std_logic             := '0';

  signal kh_r         : unsigned(1 downto 0)  := (others => '0');
  signal kw_r         : unsigned(1 downto 0)  := (others => '0');
  signal ic_r         : unsigned(7 downto 0)  := (others => '0');
  signal step_r       : unsigned(7 downto 0)  := (others => '0');

  signal w_cnt        : unsigned(11 downto 0) := (others => '0');
  signal lane_r       : unsigned(2 downto 0)  := (others => '0');
  signal flush_r      : unsigned(1 downto 0)  := (others => '0');

  signal last_coord   : std_logic;
  signal out_addr_s   : std_logic_vector(10 downto 0);

begin

  last_coord <= '1' when (oh_r  = cfg_r.out_hw_max and
                          ow_r  = cfg_r.out_hw_max and
                          ocg_r = cfg_r.ocg_max) else '0';

  p_seq : process (CLK)
  begin
    if rising_edge(CLK) then
      if RST_sync = '1' or Reg_clr = '1' then
        layer_idx_r  <= (others => '0');
        cfg_r        <= LAYER_CFG_ZERO_C;
        oh_r         <= (others => '0');
        ow_r         <= (others => '0');
        ocg_r        <= (others => '0');
        layer_done_r <= '0';
        kh_r         <= (others => '0');
        kw_r         <= (others => '0');
        ic_r         <= (others => '0');
        step_r       <= (others => '0');
        w_cnt        <= (others => '0');
        lane_r       <= (others => '0');
        flush_r      <= (others => '0');
      else
        if Layer_clr = '1' then
          layer_idx_r <= (others => '0');
        elsif Layer_inc = '1' then
          layer_idx_r <= layer_idx_r + 1;
        end if;

        if Cfg_ld = '1' then
          cfg_r <= get_layer_cfg(layer_idx_r);
        end if;

        if Coord_clr = '1' then
          oh_r         <= (others => '0');
          ow_r         <= (others => '0');
          ocg_r        <= (others => '0');
          layer_done_r <= '0';
        elsif Coord_inc = '1' then
          if last_coord = '1' then
            layer_done_r <= '1';
          elsif ocg_r = cfg_r.ocg_max then
            ocg_r <= (others => '0');
            if ow_r = cfg_r.out_hw_max then
              ow_r <= (others => '0');
              oh_r <= oh_r + 1;
            else
              ow_r <= ow_r + 1;
            end if;
          else
            ocg_r <= ocg_r + 1;
          end if;
        end if;

        if Coord_clr = '1' then
          w_cnt <= (others => '0');
        elsif Coord_inc = '1' then
          if ocg_r = cfg_r.ocg_max then
            w_cnt <= (others => '0');
          end if;
        elsif AGU_en = '1' then
          w_cnt <= w_cnt + 1;
        end if;

        if Step_clr = '1' then
          kh_r   <= (others => '0');
          kw_r   <= (others => '0');
          ic_r   <= (others => '0');
          step_r <= (others => '0');
        else
          if Step_inc = '1' then
            step_r <= step_r + 1;
          end if;
          if AGU_en = '1' then
            if ic_r = cfg_r.ic_max then
              ic_r <= (others => '0');
              if kw_r = cfg_r.k_max then
                kw_r <= (others => '0');
                if kh_r = cfg_r.k_max then
                  kh_r <= (others => '0');
                else
                  kh_r <= kh_r + 1;
                end if;
              else
                kw_r <= kw_r + 1;
              end if;
            else
              ic_r <= ic_r + 1;
            end if;
          end if;
        end if;

        if Lane_clr = '1' then
          lane_r <= (others => '0');
        elsif Lane_inc = '1' then
          lane_r <= lane_r + 1;
        end if;

        if Flush_clr = '1' then
          flush_r <= (others => '0');
        elsif Flush_inc = '1' then
          flush_r <= flush_r + 1;
        end if;
      end if;
    end if;
  end process p_seq;

  p_act_addr : process (oh_r, ow_r, ocg_r, kh_r, kw_r, ic_r, cfg_r)
    variable oh_s     : signed(6 downto 0);
    variable ow_s     : signed(6 downto 0);
    variable pad_v    : signed(6 downto 0);
    variable ih       : signed(6 downto 0);
    variable iw       : signed(6 downto 0);
    variable lim_s    : signed(6 downto 0);
    variable pad_flag : std_logic;
    variable ih_u     : unsigned(4 downto 0);
    variable iw_u     : unsigned(4 downto 0);
    variable pix_in   : unsigned(9 downto 0);
    variable icg_eff  : unsigned(4 downto 0);
    variable addr_u   : unsigned(10 downto 0);
  begin
    oh_s := signed("000" & oh_r);
    ow_s := signed("000" & ow_r);
    if cfg_r.stride_2 = '1' then
      oh_s := shift_left(oh_s, 1);
      ow_s := shift_left(ow_s, 1);
    end if;

    if cfg_r.pad_1 = '1' then
      pad_v := to_signed(1, 7);
    else
      pad_v := to_signed(0, 7);
    end if;

    ih    := oh_s + signed("00000" & kh_r) - pad_v;
    iw    := ow_s + signed("00000" & kw_r) - pad_v;
    lim_s := signed("00" & cfg_r.in_hw_max);

    if ih(6) = '1' or ih > lim_s or iw(6) = '1' or iw > lim_s then
      pad_flag := '1';
    else
      pad_flag := '0';
    end if;

    ih_u := unsigned(ih(4 downto 0));
    iw_u := unsigned(iw(4 downto 0));

    case to_integer(cfg_r.shW_in) is
      when 5      => pix_in := ih_u(4 downto 0) & iw_u(4 downto 0);
      when 4      => pix_in := "00" & ih_u(3 downto 0) & iw_u(3 downto 0);
      when 3      => pix_in := "0000" & ih_u(2 downto 0) & iw_u(2 downto 0);
      when 2      => pix_in := "000000" & ih_u(1 downto 0) & iw_u(1 downto 0);
      when others => pix_in := (others => '0');
    end case;

    if cfg_r.pe_mode = '1' then
      icg_eff  := ocg_r;
      sub_ic_0 <= "000";
    else
      icg_eff  := ic_r(7 downto 3);
      sub_ic_0 <= std_logic_vector(ic_r(2 downto 0));
    end if;

    case to_integer(cfg_r.shC_in) is
      when 1      => addr_u := pix_in(9 downto 0) & icg_eff(0);
      when 2      => addr_u := pix_in(8 downto 0) & icg_eff(1 downto 0);
      when 3      => addr_u := pix_in(7 downto 0) & icg_eff(2 downto 0);
      when 4      => addr_u := pix_in(6 downto 0) & icg_eff(3 downto 0);
      when 5      => addr_u := pix_in(5 downto 0) & icg_eff(4 downto 0);
      when others => addr_u := (others => '0');
    end case;

    if pad_flag = '1' then
      act_addr <= (others => '0');
    else
      act_addr <= std_logic_vector(addr_u);
    end if;
    is_pad_0 <= pad_flag;
  end process p_act_addr;

  p_out_addr : process (oh_r, ow_r, ocg_r, cfg_r)
    variable pix_out : unsigned(8 downto 0);
    variable out_u   : unsigned(10 downto 0);
  begin
    case to_integer(cfg_r.shW_out) is
      when 4      => pix_out := '0' & oh_r(3 downto 0) & ow_r(3 downto 0);
      when 3      => pix_out := "000" & oh_r(2 downto 0) & ow_r(2 downto 0);
      when 2      => pix_out := "00000" & oh_r(1 downto 0) & ow_r(1 downto 0);
      when others => pix_out := (others => '0');
    end case;

    case to_integer(cfg_r.shC_out) is
      when 2      => out_u := pix_out(8 downto 0) & ocg_r(1 downto 0);
      when 3      => out_u := pix_out(7 downto 0) & ocg_r(2 downto 0);
      when 4      => out_u := pix_out(6 downto 0) & ocg_r(3 downto 0);
      when 5      => out_u := pix_out(5 downto 0) & ocg_r(4 downto 0);
      when others => out_u := (others => '0');
    end case;

    out_addr_s <= std_logic_vector(out_u);
  end process p_out_addr;

  Mac_done    <= '1' when step_r      = cfg_r.mac_steps_m1                   else '0';
  Flush2_done <= '1' when flush_r     = to_unsigned(1, 2)                    else '0';
  Post_done   <= '1' when lane_r      = to_unsigned(7, 3)                    else '0';
  Flush3_done <= '1' when flush_r     = to_unsigned(3, 2)                    else '0';
  Layer_done  <= layer_done_r;
  Net_done    <= '1' when layer_idx_r = to_unsigned(LAST_LAYER_IDX_C, 5)     else '0';

  save_skip   <= cfg_r.save_skip;
  is_L18      <= cfg_r.is_L18;
  pe_mode     <= cfg_r.pe_mode;
  has_prelu   <= cfg_r.has_prelu;
  has_res     <= cfg_r.has_res;
  res_sel     <= cfg_r.res_sel;

  Layer_Idx_o <= std_logic_vector(layer_idx_r);
  w_addr      <= std_logic_vector(w_cnt);
  out_addr    <= out_addr_s;
  skip_addr   <= out_addr_s(8 downto 0);
  prm_addr    <= std_logic_vector(ocg_r) & std_logic_vector(lane_r);
  lane        <= std_logic_vector(lane_r);
  ocg_in      <= std_logic_vector(ocg_r(3 downto 0));

end architecture rtl;
