--------------------------------------------------------------------------------
-- cordic_folded.vhd
-- Folded CORDIC: N_UNITS hardware units are time-multiplexed over ITER
-- iterations, so a conversion needs ITER / N_UNITS passes.
--
--   N_UNITS = 1     -> iterative  : one unit, ITER passes  (smallest area)
--   N_UNITS = k     -> hybrid     : k units, ITER/k passes
--   1 < k < ITER
--
-- The unit count is a generic, so all of these come from the same source.
--
-- A 180 degree pre-rotation is applied when the input vector lies in the left
-- half plane. CORDIC only converges for |angle| <= sum(atan(2^-i)) = 99.88 deg,
-- so without this the core is limited to the right half; with it the core
-- covers the full circle.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cordic_pkg.all;

entity cordic_folded is
    generic (
        SIZE       : positive := 16;
        ITER       : positive := 16;
        N_UNITS    : positive := 1;
        SHIFT_BITS : positive := 5;
        -- 'true'  : 180 degree pre-rotation, core covers 0..360 deg
        -- 'false' : source behaviour, core saturates at +-99.88 deg
        FULL_CIRCLE : boolean := true);
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        start    : in  std_logic;
        x_i, y_i : in  signed(SIZE-1 downto 0);
        z_i      : in  signed(SIZE-1 downto 0);
        x_o, y_o : out signed(SIZE downto 0);
        z_o      : out signed(SIZE-1 downto 0);
        done     : out std_logic);
end entity cordic_folded;


architecture rtl of cordic_folded is

    -- ITER must be a whole number of passes
    constant N_PASS : positive := ITER / N_UNITS;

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

    type state_t is (IDLE, RUN, FINISH);

    type vec_array is array (0 to N_UNITS) of signed(SIZE downto 0);
    type ang_array is array (0 to N_UNITS) of signed(SIZE-1 downto 0);

    signal state  : state_t;
    signal pass   : natural range 0 to N_PASS-1;

    signal xr, yr : signed(SIZE downto 0);
    signal zr     : signed(SIZE-1 downto 0);
    signal flip_r : std_logic;

    -- chain of units: index 0 is the input, index N_UNITS the result
    signal cx, cy : vec_array;
    signal cz     : ang_array;

    -- input side: widen by one bit so that -x cannot overflow
    signal x_ext, y_ext : signed(SIZE downto 0);
    signal x_pre, y_pre : signed(SIZE downto 0);
    signal flip         : std_logic;

begin

    -- Catch N_UNITS values that do not divide ITER. Without this the leftover
    -- iterations are dropped silently: the result still looks correct (it is
    -- computed with fewer iterations than requested) and nothing warns you.
    assert (ITER mod N_UNITS) = 0
        report "cordic_folded: ITER must be a multiple of N_UNITS"
        severity failure;

    x_ext <= resize(x_i, SIZE+1);
    y_ext <= resize(y_i, SIZE+1);

    flip  <= '1' when (FULL_CIRCLE and x_i(SIZE-1) = '1') else '0';
    x_pre <= -x_ext when flip = '1' else x_ext;
    y_pre <= -y_ext when flip = '1' else y_ext;

    -- during IDLE the chain input is the (pre-rotated) port value,
    -- during RUN it is the register holding the previous pass
    cx(0) <= x_pre when state = IDLE else xr;
    cy(0) <= y_pre when state = IDLE else yr;
    cz(0) <= z_i   when state = IDLE else zr;

    ----------------------------------------------------------------------------
    -- N_UNITS copies of the iteration block, chained combinationally
    ----------------------------------------------------------------------------
    chain : for j in 0 to N_UNITS-1 generate
        unit_j : entity work.cordic_step
            generic map (SIZE => SIZE, SHIFT_BITS => SHIFT_BITS)
            port map (
                x_i     => cx(j),
                y_i     => cy(j),
                z_i     => cz(j),
                atan_i  => ATAN(pass*N_UNITS + j),
                shift_i => to_unsigned(pass*N_UNITS + j, SHIFT_BITS),
                x_o     => cx(j+1),
                y_o     => cy(j+1),
                z_o     => cz(j+1));
    end generate chain;

    ----------------------------------------------------------------------------
    -- control: load, run N_PASS times, signal done
    ----------------------------------------------------------------------------
    control : process (clk, rst)
    begin
        if rst = '1' then
            state  <= IDLE;
            done   <= '0';
            pass   <= 0;
            xr     <= (others => '0');
            yr     <= (others => '0');
            zr     <= (others => '0');
            flip_r <= '0';

        elsif rising_edge(clk) then
            case state is

                when IDLE =>
                    done <= '0';
                    if start = '1' then
                        xr     <= cx(0);
                        yr     <= cy(0);
                        zr     <= cz(0);
                        flip_r <= flip;
                        pass   <= 0;
                        state  <= RUN;
                    end if;

                when RUN =>
                    xr <= cx(N_UNITS);
                    yr <= cy(N_UNITS);
                    zr <= cz(N_UNITS);
                    if pass = N_PASS-1 then
                        state <= FINISH;
                    else
                        pass <= pass + 1;
                    end if;

                when FINISH =>
                    done <= '1';
                    if start = '0' then
                        state <= IDLE;
                    end if;

            end case;
        end if;
    end process control;

    ----------------------------------------------------------------------------
    -- outputs; the 180 degree offset is added back in modular arithmetic
    ----------------------------------------------------------------------------
    x_o <= xr;
    y_o <= yr;
    z_o <= zr + HALF_TURN when flip_r = '1' else zr;

end architecture rtl;
