--------------------------------------------------------------------------------
-- tb_folded.vhd
-- Self-checking sweep testbench for cordic_folded.
--
-- Sweeps the full circle (36 vectors, 10 degree step, |r| = 1000), prints one
-- CSV line per vector and a summary line with latency and accuracy.
--
-- Run with a different unit count to get a different architecture:
--     ghdl -r tb_folded -gN_UNITS=1     (iterative)
--     ghdl -r tb_folded -gN_UNITS=4     (hybrid)
--     ghdl -r tb_folded -gN_UNITS=16    (fully unrolled chain)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use std.textio.all;

entity tb_folded is
    generic (
        N_UNITS : positive := 1;
        ITER    : positive := 16;
        SIZE    : positive := 16;
        FULL_CIRCLE : boolean := true);
end entity tb_folded;


architecture sim of tb_folded is

    constant NVEC       : positive := 36;
    constant R          : integer  := 1000;
    constant DEG_PER_LSB : real    := 360.0 / real(2**SIZE);
    constant CLK_PERIOD : time     := 20 ns;
    constant TOL_DEG    : real     := 1.0;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '1';
    signal start : std_logic := '0';
    signal x_i   : signed(SIZE-1 downto 0) := (others => '0');
    signal y_i   : signed(SIZE-1 downto 0) := (others => '0');
    signal z_i   : signed(SIZE-1 downto 0) := (others => '0');
    signal x_o   : signed(SIZE downto 0);
    signal y_o   : signed(SIZE downto 0);
    signal z_o   : signed(SIZE-1 downto 0);
    signal done  : std_logic;

    function wrap180 (a : real) return real is
        variable v : real := a;
    begin
        while v >  180.0 loop v := v - 360.0; end loop;
        while v < -180.0 loop v := v + 360.0; end loop;
        return v;
    end function;

begin

    clk <= not clk after CLK_PERIOD/2;

    dut : entity work.cordic_folded
        generic map (SIZE => SIZE, ITER => ITER, N_UNITS => N_UNITS,
                     FULL_CIRCLE => FULL_CIRCLE)
        port map (clk => clk, rst => rst, start => start,
                  x_i => x_i, y_i => y_i, z_i => z_i,
                  x_o => x_o, y_o => y_o, z_o => z_o, done => done);

    stim : process
        variable l        : line;
        variable deg      : integer;
        variable ang_out  : real;
        variable err      : real;
        variable mag      : integer;
        variable lat      : integer;
        variable t0, t1   : time;
        variable t_first  : time := 0 ns;
        variable t_last   : time := 0 ns;
        variable tot_cyc  : integer := 0;
        variable max_err  : real    := 0.0;
        variable fails    : integer := 0;
        variable lat_sum  : integer := 0;
    begin
        rst <= '1';
        wait for 5.5 * CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);

        write(l, string'("idx,deg_in,ang_out_deg,ang_err_deg,mag_out,latency_clk"));
        writeline(output, l);

        for k in 0 to NVEC-1 loop
            deg := k * 10;

            wait until rising_edge(clk);
            start <= '1';
            x_i   <= to_signed(integer(round(real(R) * cos(real(deg) * MATH_PI / 180.0))), SIZE);
            y_i   <= to_signed(integer(round(real(R) * sin(real(deg) * MATH_PI / 180.0))), SIZE);
            z_i   <= (others => '0');
            t0    := now;

            wait until rising_edge(clk);
            start <= '0';

            wait until done = '1';
            wait for 1 ns;
            t1 := now;

            lat      := integer((t1 - t0) / CLK_PERIOD);
            lat_sum  := lat_sum + lat;
            if k = 0 then t_first := t0; end if;
            t_last   := t0 + lat * CLK_PERIOD;
            ang_out  := real(to_integer(z_o)) * DEG_PER_LSB;
            err      := wrap180(ang_out - real(deg));
            mag      := to_integer(x_o);

            if abs(err) > max_err then max_err := abs(err); end if;
            if abs(err) > TOL_DEG then fails := fails + 1; end if;

            write(l, integer'image(k) & "," & integer'image(deg) & "," &
                     real'image(ang_out) & "," & real'image(err) & "," &
                     integer'image(mag) & "," & integer'image(lat));
            writeline(output, l);

            wait until rising_edge(clk);
            wait until rising_edge(clk);
        end loop;

        tot_cyc := integer((t_last - t_first) / CLK_PERIOD) + 1;

        write(l, string'("SUMMARY N_UNITS=") & integer'image(N_UNITS) &
                 " vectors=" & integer'image(NVEC) &
                 " latency_clk=" & integer'image(lat_sum / NVEC) &
                 " total_cycles=" & integer'image(tot_cyc) &
                 " cycles_per_vec=" & real'image(real(tot_cyc) / real(NVEC)) &
                 " max_err_deg=" & real'image(max_err) &
                 " fails=" & integer'image(fails));
        writeline(output, l);

        if fails = 0 then
            report "RESULT: PASS" severity note;
        else
            report "RESULT: FAIL" severity failure;
        end if;

        -- end the run cleanly so that "run -all" returns in any simulator
        std.env.finish;
    end process stim;

end architecture sim;
