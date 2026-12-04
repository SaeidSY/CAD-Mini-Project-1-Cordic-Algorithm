--------------------------------------------------------------------------------
-- cordic_pipelined.vhd
-- Fully unrolled CORDIC: one hardware unit per iteration, registers between
-- the stages. A new vector can be accepted on every clock, and a result comes
-- out on every clock after the pipeline fills.
--
-- Compared with cordic_folded:
--   * ITER units instead of N_UNITS   -> more adders
--   * every shift is a constant       -> the shifters become wiring, not logic
--   * the arctan values are constants -> no ROM, no lookup address
--   * one valid bit travels with the data instead of a control FSM
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cordic_pkg.all;

entity cordic_pipelined is
    generic (
        SIZE : positive := 16;
        ITER : positive := 16;
        FULL_CIRCLE : boolean := true);
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        valid_i  : in  std_logic;
        x_i, y_i : in  signed(SIZE-1 downto 0);
        z_i      : in  signed(SIZE-1 downto 0);
        x_o, y_o : out signed(SIZE downto 0);
        z_o      : out signed(SIZE-1 downto 0);
        valid_o  : out std_logic);
end entity cordic_pipelined;


architecture rtl of cordic_pipelined is

    subtype   angle_word  is signed(SIZE-1 downto 0);
    type      atan_table_t is array (0 to ITER-1) of angle_word;

    function build_atan return atan_table_t is
        variable t : atan_table_t;
    begin
        for i in 0 to ITER-1 loop
            t(i) := to_signed(atan_int(SIZE, i), SIZE);
        end loop;
        return t;
    end function build_atan;

    -- 180 degrees in modular angle arithmetic (the sign bit alone)
    function make_half_turn return angle_word is
        variable v : angle_word := (others => '0');
    begin
        v(SIZE-1) := '1';
        return v;
    end function make_half_turn;

    constant ATAN      : atan_table_t := build_atan;
    constant HALF_TURN : angle_word := make_half_turn;

    type vec_array is array (0 to ITER) of signed(SIZE downto 0);
    type ang_array is array (0 to ITER) of signed(SIZE-1 downto 0);

    signal xp, yp : vec_array;
    signal zp     : ang_array;
    signal vp     : std_logic_vector(0 to ITER);
    signal fp     : std_logic_vector(0 to ITER);

    signal x_ext, y_ext : signed(SIZE downto 0);
    signal x_pre, y_pre : signed(SIZE downto 0);
    signal flip         : std_logic;

begin

    x_ext <= resize(x_i, SIZE+1);
    y_ext <= resize(y_i, SIZE+1);

    flip  <= '1' when (FULL_CIRCLE and x_i(SIZE-1) = '1') else '0';
    x_pre <= -x_ext when flip = '1' else x_ext;
    y_pre <= -y_ext when flip = '1' else y_ext;

    pipeline : process (clk, rst)
    begin
        if rst = '1' then
            xp <= (others => (others => '0'));
            yp <= (others => (others => '0'));
            zp <= (others => (others => '0'));
            vp <= (others => '0');
            fp <= (others => '0');

        elsif rising_edge(clk) then

            xp(0) <= x_pre;
            yp(0) <= y_pre;
            zp(0) <= z_i;
            vp(0) <= valid_i;
            fp(0) <= flip;

            -- one iteration per stage; the shift index i is a loop constant,
            -- so each stage gets its own fixed wiring
            for i in 0 to ITER-1 loop
                if yp(i) >= 0 then
                    xp(i+1) <= xp(i) + shift_right(yp(i), i);
                    yp(i+1) <= yp(i) - shift_right(xp(i), i);
                    zp(i+1) <= zp(i) + ATAN(i);
                else
                    xp(i+1) <= xp(i) - shift_right(yp(i), i);
                    yp(i+1) <= yp(i) + shift_right(xp(i), i);
                    zp(i+1) <= zp(i) - ATAN(i);
                end if;
                vp(i+1) <= vp(i);
                fp(i+1) <= fp(i);
            end loop;

        end if;
    end process pipeline;

    x_o <= xp(ITER);
    y_o <= yp(ITER);
    z_o <= zp(ITER) + HALF_TURN when fp(ITER) = '1' else zp(ITER);
    valid_o <= vp(ITER);

end architecture rtl;
