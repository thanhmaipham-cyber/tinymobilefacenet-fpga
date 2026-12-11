-------------------------------------------------------------------------------
-- File     : layer_config_pkg.vhd
-- Module   : Package dung chung & Layer_Config_ROM (18 tang x 52-bit <= 64-bit)
-- Project  : TinyMobileFaceNet-S2D Accelerator (Full-INT8, 18 tang)
-- Target   : AMD Spartan-7 XC7S25CSGA225-1 @ 100 MHz (LSI Design Contest Class 2)
-- Standard : VHDL-2008 / tuong thich VHDL-93 (pure ASCII, ieee.numeric_std)
--
-- Khop 100% voi manifest_v2.json (da kiem chung 0/106,880 byte sai lech) &
-- bo 4 dac ta V2 chuan hoa (Ma gia / FSMD / Datapath / FSM):
--   1. Hang so he thong: 18 tang (idx 0..17), OC_PAR = 8, he so Residual Add
--      Stage 2 (L09: m_skip=25491, m_branch=23713) va Stage 4 (L15: 18689, 30109).
--   2. Kieu mang dung chung cho Datapath: i8_vec8_t (8xINT8), s32_vec8_t (8x32b).
--   3. LAYER_CONFIG_ROM (18 dong x 52 bit, tong hop thanh LUT phan tan, 0 BRAM):
--      - Moi gia tri max duoc luu dang (N - 1) de bo so sanh khong ton bo tru.
--      - Luu san shW_in, shC_in, shW_out, shC_out -> AGU dich bit 0 bo nhan.
--      - ic_max = 0 voi tang DW/GDW (pe_mode='1') -> bo dem long (kh,kw,ic)
--        thong nhat dung 1 kien truc cho ca Std 3x3 (L01 12ch), PW, DW va GDW!
--   4. Ham so hoc Bit-Exact tong hop duoc (dung cho Post_Proc_2DSP):
--      - sym_round_shift : 1-bo-cong (+2^(S-1) neu >=0, +2^(S-1)-1 neu <0, >>> S)
--      - clamp_int8_sym  : bao hoa doi xung [-127, +127] (khong co -128).
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package layer_config_pkg is

  -----------------------------------------------------------------------------
  -- 1) Hang so he thong & hang so Residual Add (tu quant_params.json)
  -----------------------------------------------------------------------------
  constant NUM_LAYERS_C      : positive := 18;
  constant LAST_LAYER_IDX_C  : natural  := 17;
  constant OC_PAR_C          : positive := 8;

  -- He so nhan nguyen 18-bit co dau (vua tron cong B DSP48E1) cho Residual Add (>> 15)
  constant RES_S2_M_SKIP_C   : signed(17 downto 0) := to_signed(25491, 18);  -- L09
  constant RES_S2_M_BRANCH_C : signed(17 downto 0) := to_signed(23713, 18);  -- L09
  constant RES_S4_M_SKIP_C   : signed(17 downto 0) := to_signed(18689, 18);  -- L15
  constant RES_S4_M_BRANCH_C : signed(17 downto 0) := to_signed(30109, 18);  -- L15

  -----------------------------------------------------------------------------
  -- 2) Kieu mang du lieu dung chung giua Khoi 5, 6, 7
  -----------------------------------------------------------------------------
  type i8_vec8_t  is array (0 to 7) of signed(7 downto 0);
  type s32_vec8_t is array (0 to 7) of signed(31 downto 0);

  -----------------------------------------------------------------------------
  -- 3) Cau truc 1 dong cau hinh tang trong Layer_Config_ROM (52 bit <= 64 bit)
  -----------------------------------------------------------------------------
  type layer_cfg_t is record
    in_hw_max    : unsigned(4 downto 0);  -- H_in - 1 (= W_in - 1): 31, 15, 7, 3, 0
    out_hw_max   : unsigned(3 downto 0);  -- H_out - 1 (= W_out - 1): 15, 7, 3, 0
    ocg_max      : unsigned(4 downto 0);  -- (C_out / 8) - 1: 3, 7, 15, 31
    ic_max       : unsigned(7 downto 0);  -- Std/PW: C_in - 1 (11..255); DW/GDW: 0
    k_max        : unsigned(1 downto 0);  -- K - 1: 0 (1x1), 2 (3x3), 3 (4x4)
    stride_2     : std_logic;             -- '0': stride=1; '1': stride=2
    pad_1        : std_logic;             -- '0': pad=0;    '1': pad=1
    shW_in       : unsigned(2 downto 0);  -- log2(W_in):        5, 4, 3, 2, 0
    shC_in       : unsigned(2 downto 0);  -- log2(C_in_mem/8):  1, 2, 3, 4, 5
    shW_out      : unsigned(2 downto 0);  -- log2(W_out):       4, 3, 2, 0
    shC_out      : unsigned(2 downto 0);  -- log2(C_out/8):     2, 3, 4, 5
    mac_steps_m1 : unsigned(7 downto 0);  -- mac_steps - 1:     8..255
    pe_mode      : std_logic;             -- '0': Std/PW (1B->8); '1': DW/GDW (8B, icg=ocg)
    has_prelu    : std_logic;             -- '1': kich hoat PReLU Q0.7 (11 tang)
    save_skip    : std_logic;             -- '1': luu Skip BRAM (L06, L12)
    has_res      : std_logic;             -- '1': cong nhanh tat Residual (L09, L15)
    res_sel      : std_logic;             -- '0': Stage 2 (L09); '1': Stage 4 (L15)
    is_L18       : std_logic;             -- '1': tang cuoi L18 (ghi Emb_Out_Buf)
  end record layer_cfg_t;

  constant LAYER_CFG_ZERO_C : layer_cfg_t := (
    in_hw_max    => (others => '0'),
    out_hw_max   => (others => '0'),
    ocg_max      => (others => '0'),
    ic_max       => (others => '0'),
    k_max        => (others => '0'),
    stride_2     => '0',
    pad_1        => '0',
    shW_in       => (others => '0'),
    shC_in       => (others => '0'),
    shW_out      => (others => '0'),
    shC_out      => (others => '0'),
    mac_steps_m1 => (others => '0'),
    pe_mode      => '0',
    has_prelu    => '0',
    save_skip    => '0',
    has_res      => '0',
    res_sel      => '0',
    is_L18       => '0'
  );

  type layer_cfg_rom_t is array (0 to NUM_LAYERS_C - 1) of layer_cfg_t;

  -----------------------------------------------------------------------------
  -- 4) Bang du lieu 18 tang Layer_Config_ROM (doi chieu 100% manifest_v2.json)
  -----------------------------------------------------------------------------
  constant LAYER_CONFIG_ROM : layer_cfg_rom_t := (
    -- idx 0: L01_stem | Std 3x3, s=2, p=1 | In 12x32x32 (pad 16) -> Out 32x16x16 | steps=108
    0 => (
      in_hw_max    => to_unsigned(31, 5), out_hw_max   => to_unsigned(15, 4),
      ocg_max      => to_unsigned(3, 5),  ic_max       => to_unsigned(11, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '1', pad_1 => '1',
      shW_in       => to_unsigned(5, 3),  shC_in       => to_unsigned(1, 3),
      shW_out      => to_unsigned(4, 3),  shC_out      => to_unsigned(2, 3),
      mac_steps_m1 => to_unsigned(107, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 1: L02_dw_stem_dw | DW 3x3, s=1, p=1 | In 32x16x16 -> Out 32x16x16 | steps=9
    1 => (
      in_hw_max    => to_unsigned(15, 5), out_hw_max   => to_unsigned(15, 4),
      ocg_max      => to_unsigned(3, 5),  ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '0', pad_1 => '1',
      shW_in       => to_unsigned(4, 3),  shC_in       => to_unsigned(2, 3),
      shW_out      => to_unsigned(4, 3),  shC_out      => to_unsigned(2, 3),
      mac_steps_m1 => to_unsigned(8, 8),
      pe_mode      => '1', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 2: L03_dw_stem_pw | PW 1x1, s=1, p=0 | In 32x16x16 -> Out 32x16x16 | steps=32
    2 => (
      in_hw_max    => to_unsigned(15, 5), out_hw_max   => to_unsigned(15, 4),
      ocg_max      => to_unsigned(3, 5),  ic_max       => to_unsigned(31, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(4, 3),  shC_in       => to_unsigned(2, 3),
      shW_out      => to_unsigned(4, 3),  shC_out      => to_unsigned(2, 3),
      mac_steps_m1 => to_unsigned(31, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 3: L04_s1_exp | PW 1x1, s=1, p=0 | In 32x16x16 -> Out 64x16x16 | steps=32
    3 => (
      in_hw_max    => to_unsigned(15, 5), out_hw_max   => to_unsigned(15, 4),
      ocg_max      => to_unsigned(7, 5),  ic_max       => to_unsigned(31, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(4, 3),  shC_in       => to_unsigned(2, 3),
      shW_out      => to_unsigned(4, 3),  shC_out      => to_unsigned(3, 3),
      mac_steps_m1 => to_unsigned(31, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 4: L05_s1_dw | DW 3x3, s=2, p=1 | In 64x16x16 -> Out 64x8x8 | steps=9
    4 => (
      in_hw_max    => to_unsigned(15, 5), out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(7, 5),  ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '1', pad_1 => '1',
      shW_in       => to_unsigned(4, 3),  shC_in       => to_unsigned(3, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(3, 3),
      mac_steps_m1 => to_unsigned(8, 8),
      pe_mode      => '1', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 5: L06_s1_pw | PW 1x1, s=1, p=0 | In 64x8x8 -> Out 64x8x8 | steps=64 | SAVE SKIP (Res2)
    5 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(7, 5),  ic_max       => to_unsigned(63, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(3, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(3, 3),
      mac_steps_m1 => to_unsigned(63, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '1',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 6: L07_s2_exp | PW 1x1, s=1, p=0 | In 64x8x8 -> Out 128x8x8 | steps=64
    6 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(15, 5), ic_max       => to_unsigned(63, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(3, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(4, 3),
      mac_steps_m1 => to_unsigned(63, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 7: L08_s2_dw | DW 3x3, s=1, p=1 | In 128x8x8 -> Out 128x8x8 | steps=9
    7 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(15, 5), ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '0', pad_1 => '1',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(4, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(4, 3),
      mac_steps_m1 => to_unsigned(8, 8),
      pe_mode      => '1', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 8: L09_s2_pw | PW 1x1, s=1, p=0 | In 128x8x8 -> Out 64x8x8 | steps=128 | RES ADD Stage 2
    8 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(7, 5),  ic_max       => to_unsigned(127, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(4, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(3, 3),
      mac_steps_m1 => to_unsigned(127, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '0',
      has_res      => '1', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 9: L10_s3_exp | PW 1x1, s=1, p=0 | In 64x8x8 -> Out 256x8x8 | steps=64
    9 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(7, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(63, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(3, 3),
      shW_out      => to_unsigned(3, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(63, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 10: L11_s3_dw | DW 3x3, s=2, p=1 | In 256x8x8 -> Out 256x4x4 | steps=9
    10 => (
      in_hw_max    => to_unsigned(7, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '1', pad_1 => '1',
      shW_in       => to_unsigned(3, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(8, 8),
      pe_mode      => '1', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 11: L12_s3_pw | PW 1x1, s=1, p=0 | In 256x4x4 -> Out 128x4x4 | steps=256 | SAVE SKIP (Res4)
    11 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(15, 5), ic_max       => to_unsigned(255, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(4, 3),
      mac_steps_m1 => to_unsigned(255, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '1',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 12: L13_s4_exp | PW 1x1, s=1, p=0 | In 128x4x4 -> Out 256x4x4 | steps=128
    12 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(127, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(4, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(127, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 13: L14_s4_dw | DW 3x3, s=1, p=1 | In 256x4x4 -> Out 256x4x4 | steps=9
    13 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(2, 2),  stride_2     => '0', pad_1 => '1',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(8, 8),
      pe_mode      => '1', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 14: L15_s4_pw | PW 1x1, s=1, p=0 | In 256x4x4 -> Out 128x4x4 | steps=256 | RES ADD Stage 4
    14 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(15, 5), ic_max       => to_unsigned(255, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(4, 3),
      mac_steps_m1 => to_unsigned(255, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '0',
      has_res      => '1', res_sel   => '1', is_L18    => '0'
    ),
    -- idx 15: L16_conv_sep | PW 1x1, s=1, p=0 | In 128x4x4 -> Out 256x4x4 | steps=128
    15 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(3, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(127, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(4, 3),
      shW_out      => to_unsigned(2, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(127, 8),
      pe_mode      => '0', has_prelu => '1', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 16: L17_gdconv | GDW 4x4, s=1, p=0 | In 256x4x4 -> Out 256x1x1 | steps=16
    16 => (
      in_hw_max    => to_unsigned(3, 5),  out_hw_max   => to_unsigned(0, 4),
      ocg_max      => to_unsigned(31, 5), ic_max       => to_unsigned(0, 8),
      k_max        => to_unsigned(3, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(2, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(0, 3),  shC_out      => to_unsigned(5, 3),
      mac_steps_m1 => to_unsigned(15, 8),
      pe_mode      => '1', has_prelu => '0', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '0'
    ),
    -- idx 17: L18_linear_conv | PW 1x1, s=1, p=0 | In 256x1x1 -> Out 128x1x1 | steps=256 | EMBEDDING
    17 => (
      in_hw_max    => to_unsigned(0, 5),  out_hw_max   => to_unsigned(0, 4),
      ocg_max      => to_unsigned(15, 5), ic_max       => to_unsigned(255, 8),
      k_max        => to_unsigned(0, 2),  stride_2     => '0', pad_1 => '0',
      shW_in       => to_unsigned(0, 3),  shC_in       => to_unsigned(5, 3),
      shW_out      => to_unsigned(0, 3),  shC_out      => to_unsigned(4, 3),
      mac_steps_m1 => to_unsigned(255, 8),
      pe_mode      => '0', has_prelu => '0', save_skip => '0',
      has_res      => '0', res_sel   => '0', is_L18    => '1'
    )
  );

  -----------------------------------------------------------------------------
  -- 5) Ham tra ROM an toan & 2 ham so hoc Bit-Exact tong hop duoc
  -----------------------------------------------------------------------------
  function get_layer_cfg(idx : unsigned(4 downto 0)) return layer_cfg_t;

  -- Lam tron doi xung khoi 0 dung 1 bo cong duy nhat (khong can 2 phep dao dau):
  --   val >= 0 : (val + 2^(shift-1))     >>> shift
  --   val <  0 : (val + 2^(shift-1) - 1) >>> shift
  function sym_round_shift(val : signed; constant shift : positive) return signed;

  -- Bao hoa doi xung ve mien INT8 [-127, +127] (loai bo -128)
  function clamp_int8_sym(val : signed) return signed;

end package layer_config_pkg;

package body layer_config_pkg is

  function get_layer_cfg(idx : unsigned(4 downto 0)) return layer_cfg_t is
    variable i : natural;
  begin
    i := to_integer(idx);
    if i < NUM_LAYERS_C then
      return LAYER_CONFIG_ROM(i);
    else
      return LAYER_CFG_ZERO_C;
    end if;
  end function get_layer_cfg;

  function sym_round_shift(val : signed; constant shift : positive) return signed is
    constant W_IN  : positive := val'length;
    constant W_OUT : positive := W_IN - shift + 1;
    variable v_ext : signed(W_IN downto 0);
    variable rnd   : signed(W_IN downto 0);
    variable sum_v : signed(W_IN downto 0);
    variable sh_v  : signed(W_IN downto 0);
  begin
    v_ext := resize(val, W_IN + 1);
    if v_ext(W_IN) = '0' then
      -- So khong am (>= 0): cong +2^(shift - 1)
      rnd := to_signed(2**(shift - 1), W_IN + 1);
    else
      -- So am (< 0): cong +(2^(shift - 1) - 1) -> tuong duong toan hoc -((-val + half) >> shift)
      rnd := to_signed(2**(shift - 1) - 1, W_IN + 1);
    end if;
    sum_v := v_ext + rnd;
    sh_v  := shift_right(sum_v, shift);
    return resize(sh_v, W_OUT);
  end function sym_round_shift;

  function clamp_int8_sym(val : signed) return signed is
  begin
    if val > to_signed(127, val'length) then
      return to_signed(127, 8);
    elsif val < to_signed(-127, val'length) then
      return to_signed(-127, 8);
    else
      return resize(val, 8);
    end if;
  end function clamp_int8_sym;

end package body layer_config_pkg;
