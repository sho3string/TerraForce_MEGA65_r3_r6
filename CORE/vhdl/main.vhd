----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Wrapper for the MiSTer core that runs exclusively in the core's clock domain
--
-- Terra Force (Nichibutsu 1987) - MiSTer Arcade-ArmedF core, see rtl/terraf_core.sv
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022 and licensed under GPL v3
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;
use work.globals.all;

library xpm;
use xpm.vcomponents.all;

entity main is
   generic (
      G_VDNUM                 : natural                     -- amount of virtual drives
   );
   port (
      clk_main_i              : in  std_logic;              -- 72 MHz
      reset_soft_i            : in  std_logic;
      reset_hard_i            : in  std_logic;
      pause_i                 : in  std_logic;

      -- MiSTer core main clock speed:
      -- Make sure you pass very exact numbers here, because they are used for avoiding clock drift at derived clocks
      clk_main_speed_i        : in  natural;

      -- Video output
      video_ce_o              : out std_logic;              -- 6 MHz pixel enable
      video_ce_ovl_o          : out std_logic;              -- 12 MHz OSM overlay enable (VGA_DX = 2 x 320)
      video_red_o             : out std_logic_vector(3 downto 0);
      video_green_o           : out std_logic_vector(3 downto 0);
      video_blue_o            : out std_logic_vector(3 downto 0);
      video_vs_o              : out std_logic;              -- active high
      video_hs_o              : out std_logic;              -- active high
      video_hblank_o          : out std_logic;              -- active high
      video_vblank_o          : out std_logic;              -- active high

      -- Audio output (Signed PCM)
      audio_left_o            : out signed(15 downto 0);
      audio_right_o           : out signed(15 downto 0);

      -- M2M Keyboard interface
      kb_key_num_i            : in  integer range 0 to 79;    -- cycles through all MEGA65 keys
      kb_key_pressed_n_i      : in  std_logic;                -- low active: debounced feedback: is kb_key_num_i pressed right now?

      -- MEGA65 joysticks and paddles/mouse/potentiometers
      joy_1_up_n_i            : in  std_logic;
      joy_1_down_n_i          : in  std_logic;
      joy_1_left_n_i          : in  std_logic;
      joy_1_right_n_i         : in  std_logic;
      joy_1_fire_n_i          : in  std_logic;

      joy_2_up_n_i            : in  std_logic;
      joy_2_down_n_i          : in  std_logic;
      joy_2_left_n_i          : in  std_logic;
      joy_2_right_n_i         : in  std_logic;
      joy_2_fire_n_i          : in  std_logic;

      pot1_x_i                : in  std_logic_vector(7 downto 0);
      pot1_y_i                : in  std_logic_vector(7 downto 0);
      pot2_x_i                : in  std_logic_vector(7 downto 0);
      pot2_y_i                : in  std_logic_vector(7 downto 0);

      -- ROM download bus from QNICE (see mega65.vhd for the packed map)
      dn_clk_i                : in  std_logic;
      dn_addr_i               : in  std_logic_vector(24 downto 0);
      dn_data_i               : in  std_logic_vector(7 downto 0);
      dn_wr_i                 : in  std_logic;

      debug_led_o             : out std_logic;

      osm_control_i           : in  std_logic_vector(255 downto 0)
   );
end entity main;

architecture synthesis of main is

---------------------------------------------------------------------------
-- Components
---------------------------------------------------------------------------

component dualport_2clk_ram
   generic (
      FALLING_A  : boolean := false;
      FALLING_B  : boolean := false;
      ADDR_WIDTH : integer := 8
   );
   port (
      clock_a   : in  std_logic;
      clen_a    : in  std_logic := '1';
      address_a : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
      q_a       : out std_logic_vector(7 downto 0);
      clock_b   : in  std_logic;
      clen_b    : in  std_logic := '1';
      address_b : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
      data_b    : in  std_logic_vector(7 downto 0);
      wren_b    : in  std_logic
   );
end component;

-- rtl/terraf_core.sv (generated from the MiSTer Arcade-ArmedF top level)
component terraf_core
   generic (
      PCB : integer := 0
   );
   port (
      clk_sys        : in  std_logic;
      reset_in       : in  std_logic;
      pause          : in  std_logic;

      joy0           : in  std_logic_vector(15 downto 0);
      joy1           : in  std_logic_vector(15 downto 0);
      service        : in  std_logic;
      test           : in  std_logic;

      dsw_a          : in  std_logic_vector(7 downto 0);
      dsw_b          : in  std_logic_vector(7 downto 0);

      ce_pix         : out std_logic;
      red            : out std_logic_vector(3 downto 0);
      green          : out std_logic_vector(3 downto 0);
      blue           : out std_logic_vector(3 downto 0);
      hsync          : out std_logic;
      vsync          : out std_logic;
      hblank         : out std_logic;
      vblank         : out std_logic;

      audio_l        : out std_logic_vector(15 downto 0);
      audio_r        : out std_logic_vector(15 downto 0);

      prog_rom_addr  : out std_logic_vector(23 downto 1);
      prog_rom_data  : in  std_logic_vector(15 downto 0);

      snd_rom_addr   : out std_logic_vector(15 downto 0);
      snd_rom_data   : in  std_logic_vector(7 downto 0);

      spr_rom_addr   : out std_logic_vector(17 downto 0);
      spr_rom_data   : in  std_logic_vector(31 downto 0);

      gfx1_rom_addr  : out std_logic_vector(14 downto 0);
      gfx1_rom_data  : in  std_logic_vector(7 downto 0);
      gfx2_rom_addr  : out std_logic_vector(17 downto 0);
      gfx2_rom_data  : in  std_logic_vector(7 downto 0);
      gfx3_rom_addr  : out std_logic_vector(16 downto 0);
      gfx3_rom_data  : in  std_logic_vector(7 downto 0);

      nb_rom_addr    : out std_logic_vector(13 downto 0);
      nb_rom_data    : in  std_logic_vector(7 downto 0)
   );
end component;

---------------------------------------------------------------------------
-- Signals
---------------------------------------------------------------------------

signal keyboard_n       : std_logic_vector(79 downto 0);

signal reset_async      : std_logic;
signal reset_72         : std_logic;

-- core ROM ports
signal prog_rom_addr    : std_logic_vector(23 downto 1);
signal prog_rom_data    : std_logic_vector(15 downto 0);
signal prog_lo_even     : std_logic_vector(7 downto 0);
signal prog_lo_odd      : std_logic_vector(7 downto 0);
signal prog_hi_even     : std_logic_vector(7 downto 0);
signal prog_hi_odd      : std_logic_vector(7 downto 0);

signal snd_rom_addr     : std_logic_vector(15 downto 0);
signal snd_rom_data     : std_logic_vector(7 downto 0);

signal spr_rom_addr     : std_logic_vector(17 downto 0);
signal spr_rom_data     : std_logic_vector(31 downto 0);
signal spr_bram_data    : std_logic_vector(31 downto 0);
signal spr_oob_d        : std_logic;

signal gfx1_rom_addr    : std_logic_vector(14 downto 0);
signal gfx1_rom_data    : std_logic_vector(7 downto 0);
signal gfx2_rom_addr    : std_logic_vector(17 downto 0);
signal gfx2_rom_data    : std_logic_vector(7 downto 0);
signal gfx2_bram_data   : std_logic_vector(7 downto 0);
signal gfx2_oob_d       : std_logic;
signal gfx3_rom_addr    : std_logic_vector(16 downto 0);
signal gfx3_rom_data    : std_logic_vector(7 downto 0);

signal nb_rom_addr      : std_logic_vector(13 downto 0);
signal nb_rom_data      : std_logic_vector(7 downto 0);

signal ce_pix           : std_logic;
signal ovl_cnt          : unsigned(3 downto 0) := (others => '0');
signal core_audio       : std_logic_vector(15 downto 0);

-- download write enables (QNICE clock domain)
signal dn_prog_lo_even_we : std_logic;
signal dn_prog_lo_odd_we  : std_logic;
signal dn_prog_hi_even_we : std_logic;
signal dn_prog_hi_odd_we  : std_logic;
signal dn_snd_we          : std_logic;
signal dn_text_we         : std_logic;
signal dn_fg_we           : std_logic;
signal dn_bg_we           : std_logic;
signal dn_spr_we          : std_logic_vector(3 downto 0);
signal dn_nb_we           : std_logic;
signal dn_a               : unsigned(24 downto 0);

-- controls
signal joy0             : std_logic_vector(15 downto 0);
signal joy1             : std_logic_vector(15 downto 0);
signal dsw_a            : std_logic_vector(7 downto 0);
signal dsw_b            : std_logic_vector(7 downto 0);
signal test_mode        : std_logic := '0';
signal f1_d             : std_logic := '1';
signal core_pause       : std_logic;

signal pot1_val         : std_logic_vector(7 downto 0);
signal pot2_val         : std_logic_vector(7 downto 0);
signal potxy_sw         : std_logic;
signal pot_pol_sw       : std_logic;
signal kb_mode          : std_logic;
signal joy0_kb          : std_logic_vector(15 downto 0);
signal joy0_joy         : std_logic_vector(15 downto 0);
signal fire2_p1_n       : std_logic := '1';
signal fire2_p2_n       : std_logic := '1';

-- MEGA65 keys
constant m65_1          : integer := 56; -- Player 1 start
constant m65_2          : integer := 59; -- Player 2 start
constant m65_5          : integer := 16; -- Coin A
constant m65_6          : integer := 19; -- Coin B
constant m65_9          : integer := 32; -- Service coin
constant m65_f1         : integer := 4;  -- Test mode (toggle)
constant m65_up_crsr    : integer := 73; -- P1 up
constant m65_vert_crsr  : integer := 7;  -- P1 down
constant m65_left_crsr  : integer := 74; -- P1 left
constant m65_horz_crsr  : integer := 2;  -- P1 right
constant m65_z          : integer := 12; -- P1 Beam Cannon
constant m65_x          : integer := 23; -- P1 Hyper Missile
constant m65_capslock   : integer := 72; -- Pause

begin

   ---------------------------------------------------------------------------
   -- Reset
   ---------------------------------------------------------------------------

   reset_async <= reset_hard_i or reset_soft_i;

   i_reset_72 : xpm_cdc_async_rst
      generic map (
         RST_ACTIVE_HIGH => 1,
         DEST_SYNC_FF    => 6
      )
      port map (
         src_arst  => reset_async,
         dest_clk  => clk_main_i,
         dest_arst => reset_72
      );

   debug_led_o <= '0';

   ---------------------------------------------------------------------------
   -- Controls. The core takes the MiSTer joystick layout, active high:
   --   [0] right [1] left [2] down [3] up [4] Beam Cannon [5] Hyper Missile
   --   [8] start [9] coin
   ---------------------------------------------------------------------------

   potxy_sw   <= osm_control_i(C_MENU_SECOND_FIRE);   -- POTY item selected = '1' = POTY
   pot_pol_sw <= osm_control_i(C_MENU_POTPOL);        -- 1 = active low, 0 = active high

   second_button_proc : process(all)
   begin
      if potxy_sw = '0' then
         pot1_val <= pot1_x_i;
         pot2_val <= pot2_x_i;
      else
         pot1_val <= pot1_y_i;
         pot2_val <= pot2_y_i;
      end if;

      fire2_p1_n <= '1';
      fire2_p2_n <= '1';
      if pot_pol_sw = '1' then
         if unsigned(pot1_val) <  unsigned'(x"80") then fire2_p1_n <= '0'; end if;
         if unsigned(pot2_val) <  unsigned'(x"80") then fire2_p2_n <= '0'; end if;
      else
         if unsigned(pot1_val) >= unsigned'(x"80") then fire2_p1_n <= '0'; end if;
         if unsigned(pot2_val) >= unsigned'(x"80") then fire2_p2_n <= '0'; end if;
      end if;
   end process second_button_proc;

   -- Player 1 uses EITHER the joystick in port 1 OR the keyboard, chosen in the OSD.
   -- Coin, start, service, test and pause keys always work.
   kb_mode <= osm_control_i(C_MENU_INPUT_KEYB);

   joy0_kb <= (
      0      => not keyboard_n(m65_horz_crsr),
      1      => not keyboard_n(m65_left_crsr),
      2      => not keyboard_n(m65_vert_crsr),
      3      => not keyboard_n(m65_up_crsr),
      4      => not keyboard_n(m65_z),             -- Beam Cannon
      5      => not keyboard_n(m65_x),             -- Hyper Missile
      8      => not keyboard_n(m65_1),
      9      => not keyboard_n(m65_5),
      others => '0');

   joy0_joy <= (
      0      => not joy_1_right_n_i,
      1      => not joy_1_left_n_i,
      2      => not joy_1_down_n_i,
      3      => not joy_1_up_n_i,
      4      => not joy_1_fire_n_i,                -- Beam Cannon
      5      => not fire2_p1_n,                    -- Hyper Missile (POTX/POTY)
      8      => not keyboard_n(m65_1),
      9      => not keyboard_n(m65_5),
      others => '0');

   joy0 <= joy0_kb when kb_mode = '1' else joy0_joy;

   joy1 <= (
      0      => not joy_2_right_n_i,
      1      => not joy_2_left_n_i,
      2      => not joy_2_down_n_i,
      3      => not joy_2_up_n_i,
      4      => not joy_2_fire_n_i,
      5      => not fire2_p2_n,
      8      => not keyboard_n(m65_2),
      9      => not keyboard_n(m65_6),
      others => '0');

   -- F1 toggles the test switch, like F2 on MiSTer
   p_test : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         f1_d <= keyboard_n(m65_f1);
         if f1_d = '1' and keyboard_n(m65_f1) = '0' then
            test_mode <= not test_mode;
         end if;
      end if;
   end process p_test;

   core_pause <= pause_i or not keyboard_n(m65_capslock);

   -- DIP switches: menu item selected = switch bit 0 (MRA values).
   -- The core samples them while in reset, so changes apply after a reset.
   dsw_a <= not (osm_control_i(C_MENU_SW1_7) & osm_control_i(C_MENU_SW1_6) &
                 osm_control_i(C_MENU_SW1_5) & osm_control_i(C_MENU_SW1_4) &
                 osm_control_i(C_MENU_SW1_3) & osm_control_i(C_MENU_SW1_2) &
                 osm_control_i(C_MENU_SW1_1) & osm_control_i(C_MENU_SW1_0));

   dsw_b <= not (osm_control_i(C_MENU_SW2_7) & osm_control_i(C_MENU_SW2_6) &
                 osm_control_i(C_MENU_SW2_5) & osm_control_i(C_MENU_SW2_4) &
                 osm_control_i(C_MENU_SW2_3) & osm_control_i(C_MENU_SW2_2) &
                 osm_control_i(C_MENU_SW2_1) & osm_control_i(C_MENU_SW2_0));

   ---------------------------------------------------------------------------
   -- The core
   ---------------------------------------------------------------------------

   i_terraf : terraf_core
      generic map (
         PCB => 0                      -- Terra Force
      )
      port map (
         clk_sys        => clk_main_i,
         reset_in       => reset_72,
         pause          => core_pause,

         joy0           => joy0,
         joy1           => joy1,
         service        => not keyboard_n(m65_9),
         test           => test_mode,

         dsw_a          => dsw_a,
         dsw_b          => dsw_b,

         ce_pix         => ce_pix,
         red            => video_red_o,
         green          => video_green_o,
         blue           => video_blue_o,
         hsync          => video_hs_o,
         vsync          => video_vs_o,
         hblank         => video_hblank_o,
         vblank         => video_vblank_o,

         audio_l        => core_audio,
         audio_r        => open,

         prog_rom_addr  => prog_rom_addr,
         prog_rom_data  => prog_rom_data,
         snd_rom_addr   => snd_rom_addr,
         snd_rom_data   => snd_rom_data,
         spr_rom_addr   => spr_rom_addr,
         spr_rom_data   => spr_rom_data,
         gfx1_rom_addr  => gfx1_rom_addr,
         gfx1_rom_data  => gfx1_rom_data,
         gfx2_rom_addr  => gfx2_rom_addr,
         gfx2_rom_data  => gfx2_rom_data,
         gfx3_rom_addr  => gfx3_rom_addr,
         gfx3_rom_data  => gfx3_rom_data,
         nb_rom_addr    => nb_rom_addr,
         nb_rom_data    => nb_rom_data
      );

   audio_left_o  <= signed(core_audio);
   audio_right_o <= signed(core_audio);

   -- 6 MHz pixel enable from the core, 12 MHz overlay enable in phase with it
   video_ce_o <= ce_pix;

   p_ovl : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         if ce_pix = '1' then
            ovl_cnt <= (others => '0');
         else
            ovl_cnt <= ovl_cnt + 1;
         end if;
      end if;
   end process p_ovl;

   video_ce_ovl_o <= '1' when ce_pix = '1' or ovl_cnt = 5 else '0';

   ---------------------------------------------------------------------------
   -- ROM download decode (QNICE clock domain), packed map from mega65.vhd:
   --   $000000-$05FFFF  68000 program (even byte = high byte)  384 KB
   --   $060000-$06FFFF  Z80 sound                               64 KB
   --   $070000-$077FFF  text characters                         32 KB
   --   $080000-$09FFFF  foreground tiles                       128 KB
   --   $0A0000-$0BFFFF  background tiles                       128 KB
   --   $0C0000-$0DFFFF  sprites (byte 4n = bits 31:24)         128 KB
   --   $0E0000-$0E3FFF  NB1414M4 data                           16 KB
   ---------------------------------------------------------------------------

   dn_a <= unsigned(dn_addr_i);

   dn_prog_lo_even_we <= dn_wr_i when dn_a <  16#040000#                         and dn_a(0) = '0' else '0';
   dn_prog_lo_odd_we  <= dn_wr_i when dn_a <  16#040000#                         and dn_a(0) = '1' else '0';
   dn_prog_hi_even_we <= dn_wr_i when dn_a >= 16#040000# and dn_a < 16#060000# and dn_a(0) = '0' else '0';
   dn_prog_hi_odd_we  <= dn_wr_i when dn_a >= 16#040000# and dn_a < 16#060000# and dn_a(0) = '1' else '0';
   dn_snd_we          <= dn_wr_i when dn_a >= 16#060000# and dn_a < 16#070000# else '0';
   dn_text_we         <= dn_wr_i when dn_a >= 16#070000# and dn_a < 16#078000# else '0';
   dn_fg_we           <= dn_wr_i when dn_a >= 16#080000# and dn_a < 16#0A0000# else '0';
   dn_bg_we           <= dn_wr_i when dn_a >= 16#0A0000# and dn_a < 16#0C0000# else '0';
   dn_nb_we           <= dn_wr_i when dn_a >= 16#0E0000# and dn_a < 16#0E4000# else '0';

   g_spr_we : for i in 0 to 3 generate
      dn_spr_we(i) <= dn_wr_i when dn_a >= 16#0C0000# and dn_a < 16#0E0000# and
                                   to_integer(dn_a(1 downto 0)) = i else '0';
   end generate g_spr_we;

   ---------------------------------------------------------------------------
   -- 68000 program ROM: 192K words = 128K-word bank + 64K-word bank,
   -- each as an even (high) and odd (low) byte lane
   ---------------------------------------------------------------------------

   i_prog_lo_even : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 17)
      port map (
         clock_a   => clk_main_i,
         address_a => prog_rom_addr(17 downto 1),
         q_a       => prog_lo_even,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(17 downto 1),
         data_b    => dn_data_i,
         wren_b    => dn_prog_lo_even_we
      );

   i_prog_lo_odd : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 17)
      port map (
         clock_a   => clk_main_i,
         address_a => prog_rom_addr(17 downto 1),
         q_a       => prog_lo_odd,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(17 downto 1),
         data_b    => dn_data_i,
         wren_b    => dn_prog_lo_odd_we
      );

   i_prog_hi_even : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 16)
      port map (
         clock_a   => clk_main_i,
         address_a => prog_rom_addr(16 downto 1),
         q_a       => prog_hi_even,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(16 downto 1),
         data_b    => dn_data_i,
         wren_b    => dn_prog_hi_even_we
      );

   i_prog_hi_odd : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 16)
      port map (
         clock_a   => clk_main_i,
         address_a => prog_rom_addr(16 downto 1),
         q_a       => prog_hi_odd,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(16 downto 1),
         data_b    => dn_data_i,
         wren_b    => dn_prog_hi_odd_we
      );

   -- the core only uses the data when the address has been stable for a clock,
   -- so selecting the bank with the live address bit is safe
   prog_rom_data <= prog_hi_even & prog_hi_odd when prog_rom_addr(18) = '1' else
                    prog_lo_even & prog_lo_odd;

   ---------------------------------------------------------------------------
   -- Z80 sound ROM
   ---------------------------------------------------------------------------

   i_snd_rom : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 16)
      port map (
         clock_a   => clk_main_i,
         address_a => snd_rom_addr,
         q_a       => snd_rom_data,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(15 downto 0),
         data_b    => dn_data_i,
         wren_b    => dn_snd_we
      );

   ---------------------------------------------------------------------------
   -- Tile ROMs, read on the 6 MHz pixel enable (as the MiSTer BRAMs)
   ---------------------------------------------------------------------------

   i_text_rom : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 15)
      port map (
         clock_a   => clk_main_i,
         clen_a    => ce_pix,
         address_a => gfx1_rom_addr,
         q_a       => gfx1_rom_data,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(14 downto 0),
         data_b    => dn_data_i,
         wren_b    => dn_text_we
      );

   i_fg_rom : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 17)
      port map (
         clock_a   => clk_main_i,
         clen_a    => ce_pix,
         address_a => gfx2_rom_addr(16 downto 0),
         q_a       => gfx2_bram_data,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(16 downto 0),
         data_b    => dn_data_i,
         wren_b    => dn_fg_we
      );

   -- Terra Force fills only the first 128 KB of the foreground region; MiSTer
   -- reads $FF above it (MRA padding), so do the same
   p_fg_oob : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         if ce_pix = '1' then
            gfx2_oob_d <= gfx2_rom_addr(17);
         end if;
      end if;
   end process p_fg_oob;

   gfx2_rom_data <= x"FF" when gfx2_oob_d = '1' else gfx2_bram_data;

   i_bg_rom : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 17)
      port map (
         clock_a   => clk_main_i,
         clen_a    => ce_pix,
         address_a => gfx3_rom_addr,
         q_a       => gfx3_rom_data,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(16 downto 0),
         data_b    => dn_data_i,
         wren_b    => dn_bg_we
      );

   ---------------------------------------------------------------------------
   -- Sprite ROM: 32K x 32 bit as four byte lanes. Lane 0 = bits 31:24.
   ---------------------------------------------------------------------------

   g_spr_rom : for i in 0 to 3 generate
      i_spr_rom : dualport_2clk_ram
         generic map (FALLING_B => true, ADDR_WIDTH => 15)
         port map (
            clock_a   => clk_main_i,
            address_a => spr_rom_addr(14 downto 0),
            q_a       => spr_bram_data(31 - 8*i downto 24 - 8*i),
            clock_b   => dn_clk_i,
            address_b => dn_addr_i(16 downto 2),
            data_b    => dn_data_i,
            wren_b    => dn_spr_we(i)
         );
   end generate g_spr_rom;

   -- above 128 KB the MRA pads with $FF
   p_spr_oob : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         if spr_rom_addr(17 downto 15) /= "000" then
            spr_oob_d <= '1';
         else
            spr_oob_d <= '0';
         end if;
      end if;
   end process p_spr_oob;

   spr_rom_data <= x"FFFFFFFF" when spr_oob_d = '1' else spr_bram_data;

   ---------------------------------------------------------------------------
   -- NB1414M4 data ROM
   ---------------------------------------------------------------------------

   i_nb_rom : dualport_2clk_ram
      generic map (FALLING_B => true, ADDR_WIDTH => 14)
      port map (
         clock_a   => clk_main_i,
         address_a => nb_rom_addr,
         q_a       => nb_rom_data,
         clock_b   => dn_clk_i,
         address_b => dn_addr_i(13 downto 0),
         data_b    => dn_data_i,
         wren_b    => dn_nb_we
      );

   ---------------------------------------------------------------------------
   -- Keyboard
   ---------------------------------------------------------------------------

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i           => clk_main_i,
         key_num_i            => kb_key_num_i,
         key_pressed_n_i      => kb_key_pressed_n_i,
         example_n_o          => keyboard_n
      ); -- i_keyboard

end architecture synthesis;
