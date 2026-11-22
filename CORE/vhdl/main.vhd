----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Wrapper for the MiSTer core that runs exclusively in the core's clock domain
--
-- Terra Force (Nichibutsu) - MiSTer Arcade-ArmedF core
--
-- STEP 1: video timing bring-up only.
--   Uses the unmodified MiSTer rtl/video_timing.v at 72 MHz with a 6 MHz pixel
--   enable and draws a test pattern into the 320x240 active area.
--   Expected: 6.000 MHz pixel clock, 387 x 263 total, 15.504 kHz H, ~58.95 Hz V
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

      -- ROM download bus from QNICE (unused in step 1)
      dn_clk_i                : in  std_logic;
      dn_addr_i               : in  std_logic_vector(24 downto 0);
      dn_data_i               : in  std_logic_vector(7 downto 0);
      dn_wr_i                 : in  std_logic;

      debug_led_o             : out std_logic;

      osm_control_i           : in  std_logic_vector(255 downto 0)
   );
end entity main;

architecture synthesis of main is

-- MiSTer Arcade-ArmedF rtl/video_timing.v (Verilog, used unmodified)
component video_timing
   port (
      clk       : in  std_logic;
      clk_pix   : in  std_logic;
      reset     : in  std_logic;
      h288      : in  std_logic;
      hs_offset : in  std_logic_vector(3 downto 0);
      vs_offset : in  std_logic_vector(3 downto 0);
      hs_width  : in  std_logic_vector(3 downto 0);
      vs_width  : in  std_logic_vector(3 downto 0);
      hc        : out std_logic_vector(8 downto 0);
      vc        : out std_logic_vector(8 downto 0);
      hsync     : out std_logic;
      vsync     : out std_logic;
      hbl       : out std_logic;
      vbl       : out std_logic
   );
end component;

signal keyboard_n    : std_logic_vector(79 downto 0);

signal reset_async   : std_logic;
signal reset_72      : std_logic;

-- Clock enables derived from 72 MHz, same scheme as the MiSTer core (CLKSYS = 72)
signal clk_div       : unsigned(3 downto 0) := (others => '0');   -- 0 .. 11
signal ce_6m         : std_logic := '0';                          -- 72 / 12
signal ce_12m        : std_logic := '0';                          -- 72 / 6  (OSM overlay)

-- Timing generator outputs
signal hc            : std_logic_vector(8 downto 0);
signal vc            : std_logic_vector(8 downto 0);
signal hsync         : std_logic;
signal vsync         : std_logic;
signal hbl           : std_logic;
signal vbl           : std_logic;

-- Test pattern
signal pat_r         : std_logic_vector(3 downto 0);
signal pat_g         : std_logic_vector(3 downto 0);
signal pat_b         : std_logic_vector(3 downto 0);

begin

   audio_left_o  <= (others => '0');
   audio_right_o <= (others => '0');
   debug_led_o   <= '0';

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

   ---------------------------------------------------------------------------
   -- Clock enables: 6 MHz pixel and 12 MHz overlay, phase-aligned
   ---------------------------------------------------------------------------

   p_ce : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         ce_6m  <= '0';
         ce_12m <= '0';

         if clk_div = 11 then
            clk_div <= (others => '0');
         else
            clk_div <= clk_div + 1;
         end if;

         if clk_div = 11 then
            ce_6m  <= '1';
            ce_12m <= '1';
         elsif clk_div = 5 then
            ce_12m <= '1';
         end if;
      end if;
   end process p_ce;

   video_ce_o     <= ce_6m;
   video_ce_ovl_o <= ce_12m;

   ---------------------------------------------------------------------------
   -- MiSTer timing generator: 387 x 263, 320x240 active (Terra Force board)
   ---------------------------------------------------------------------------

   i_video_timing : video_timing
      port map (
         clk       => clk_main_i,
         clk_pix   => ce_6m,
         reset     => reset_72,
         h288      => '0',                 -- '1' only for Legion / Crazy Climber 2
         hs_offset => "0000",
         vs_offset => "0000",
         hs_width  => "0000",
         vs_width  => "0000",
         hc        => hc,
         vc        => vc,
         hsync     => hsync,
         vsync     => vsync,
         hbl       => hbl,
         vbl       => vbl
      );

   ---------------------------------------------------------------------------
   -- Test pattern (registered on ce_6m, same latency as hbl/vbl)
   --   x = hc - 16, y = vc - 16  (active area starts at HBL_END/VBL_END = 16)
   --   1-pixel white border on the 320x240 edges -> checks nothing is cropped
   --   8 colour bars of 40 px, lower half gets a 16x16 checkerboard
   ---------------------------------------------------------------------------

   p_pattern : process(clk_main_i)
      variable x : unsigned(8 downto 0);
      variable y : unsigned(8 downto 0);
      variable bar : natural range 0 to 15;
   begin
      if rising_edge(clk_main_i) then
         if ce_6m = '1' then
            x := unsigned(hc) - 16;
            y := unsigned(vc) - 16;
            bar := to_integer(x) / 40;

            if x = 0 or x = 319 or y = 0 or y = 239 then
               pat_r <= x"F"; pat_g <= x"F"; pat_b <= x"F";
            elsif y >= 120 then
               if (x(4) xor y(4)) = '1' then
                  pat_r <= x"F"; pat_g <= x"F"; pat_b <= x"F";
               else
                  pat_r <= x"0"; pat_g <= x"0"; pat_b <= x"0";
               end if;
            else
               -- bars: white, yellow, cyan, green, magenta, red, blue, black
               case bar is
                  when 0      => pat_r <= x"F"; pat_g <= x"F"; pat_b <= x"F";
                  when 1      => pat_r <= x"F"; pat_g <= x"F"; pat_b <= x"0";
                  when 2      => pat_r <= x"0"; pat_g <= x"F"; pat_b <= x"F";
                  when 3      => pat_r <= x"0"; pat_g <= x"F"; pat_b <= x"0";
                  when 4      => pat_r <= x"F"; pat_g <= x"0"; pat_b <= x"F";
                  when 5      => pat_r <= x"F"; pat_g <= x"0"; pat_b <= x"0";
                  when 6      => pat_r <= x"0"; pat_g <= x"0"; pat_b <= x"F";
                  when others => pat_r <= x"0"; pat_g <= x"0"; pat_b <= x"0";
               end case;
            end if;
         end if;
      end if;
   end process p_pattern;

   video_red_o    <= pat_r when hbl = '0' and vbl = '0' else x"0";
   video_green_o  <= pat_g when hbl = '0' and vbl = '0' else x"0";
   video_blue_o   <= pat_b when hbl = '0' and vbl = '0' else x"0";
   video_hs_o     <= hsync;
   video_vs_o     <= vsync;
   video_hblank_o <= hbl;
   video_vblank_o <= vbl;

   ---------------------------------------------------------------------------
   -- Keyboard (kept for the next steps)
   ---------------------------------------------------------------------------

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i           => clk_main_i,
         key_num_i            => kb_key_num_i,
         key_pressed_n_i      => kb_key_pressed_n_i,
         example_n_o          => keyboard_n
      ); -- i_keyboard

end architecture synthesis;