--------------------------------------------------------------------------------
-- tb_pipelined.vhd
-- Streaming testbench for cordic_pipelined.
--
-- Vectors are pushed in on consecutive clocks (valid_i = '1'), so the design
-- is exercised at full throughput. Results are checked in order as valid_o
-- rises, and the total cycle count gives the measured throughput.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use std.textio.all;

entity tb_pipelined is
    generic (
        ITER : positive := 16;
        SIZE : positive := 16;
        FULL_CIRCLE : boolean := true);
end entity tb_pipelined;


architecture sim of tb_pipelined is

    constant NVEC        : positive := 36;
    constant R           : integer  := 1000;
    constant DEG_PER_LSB : real     := 360.0 / real(2**SIZE);
    constant CLK_PERIOD  : time     := 20 ns;
    constant TOL_DEG     : real     := 1.0;

    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal valid_i : std_logic := '0';
    signal x_i     : signed(SIZE-1 downto 0) := (others => '0');
    signal y_i     : signed(SIZE-1 downto 0) := (others => '0');
    signal z_i     : signed(SIZE-1 downto 0) := (others => '0');
    signal x_o     : signed(SIZE downto 0);
    signal y_o     : signed(SIZE downto 0);
    signal z_o     : signed(SIZE-1 downto 0);
    signal valid_o : std_logic;

    signal n_out : integer := 0;
    signal cyc   : integer := 0;

    function wrap180 (a : real) return real is
        variable v : real := a;
    begin
        while v >  180.0 loop v := v - 360.0; end loop;
        while v < -180.0 loop v := v + 360.0; end loop;
        return v;
    end function;

begin

    clk <= not clk after CLK_PERIOD/2;

    dut : entity work.cordic_pipelined
        generic map (SIZE => SIZE, ITER => ITER, FULL_CIRCLE => FULL_CIRCLE)
        port map (clk => clk, rst => rst, valid_i => valid_i,
                  x_i => x_i, y_i => y_i, z_i => z_i,
                  x_o => x_o, y_o => y_o, z_o => z_o, valid_o => valid_o);

    ----------------------------------------------------------------------------
    -- free running cycle counter, used for the throughput measurement
    ----------------------------------------------------------------------------
    count : process (clk)
    begin
        if rising_edge(clk) then
            if rst = '0' then
                cyc <= cyc + 1;
            end if;
        end if;
    end process count;

    ----------------------------------------------------------------------------
    -- stimulus: one vector per clock, no gaps
    ----------------------------------------------------------------------------
    feed : process
    begin
        rst <= '1';
        wait for 5.5 * CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);

        for k in 0 to NVEC-1 loop
            valid_i <= '1';
            x_i <= to_signed(integer(round(real(R) * cos(real(k*10) * MATH_PI / 180.0))), SIZE);
            y_i <= to_signed(integer(round(real(R) * sin(real(k*10) * MATH_PI / 180.0))), SIZE);
            z_i <= (others => '0');
            wait until rising_edge(clk);
        end loop;

        valid_i <= '0';

        for k in 0 to ITER + 4 loop
            wait until rising_edge(clk);
        end loop;

        wait;
    end process feed;

    ----------------------------------------------------------------------------
    -- checker: compare every valid output with the expected angle
    ----------------------------------------------------------------------------
    check : process (clk)
        variable l       : line;
        variable ang_out : real;
        variable err     : real;
        variable max_err : real    := 0.0;
        variable fails   : integer := 0;
        variable first   : boolean := true;
        variable start_c : integer := 0;
        variable lat     : integer := 0;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                n_out <= 0;
                max_err := 0.0;
                fails   := 0;
                first   := true;
            elsif valid_o = '1' and n_out < NVEC then

                if first then
                    start_c := cyc;
                    lat     := cyc - 1;      -- first result appears after ITER+1 edges
                    first   := false;
                    write(l, string'("idx,deg_in,ang_out_deg,ang_err_deg,mag_out,cycle"));
                    writeline(output, l);
                end if;

                ang_out := real(to_integer(z_o)) * DEG_PER_LSB;
                err     := wrap180(ang_out - real(n_out * 10));

                if abs(err) > max_err then max_err := abs(err); end if;
                if abs(err) > TOL_DEG then fails := fails + 1; end if;

                write(l, integer'image(n_out) & "," & integer'image(n_out*10) & "," &
                         real'image(ang_out) & "," & real'image(err) & "," &
                         integer'image(to_integer(x_o)) & "," & integer'image(cyc));
                writeline(output, l);

                n_out <= n_out + 1;

                if n_out = NVEC-1 then
                    write(l, string'("SUMMARY ITER=") & integer'image(ITER) &
                             " vectors=" & integer'image(NVEC) &
                             " latency_clk=" & integer'image(lat) &
                             " total_cycles=" & integer'image(cyc - start_c + 1) &
                             " cycles_per_vec=" & real'image(real(cyc - start_c + 1) / real(NVEC)) &
                             " max_err_deg=" & real'image(max_err) &
                             " fails=" & integer'image(fails));
                    writeline(output, l);
                    if fails = 0 then
                        report "RESULT: PASS" severity note;
                    else
                        report "RESULT: FAIL" severity failure;
                    end if;

                    -- end the run cleanly so that "run -all" returns
                    std.env.finish;
                end if;

            end if;
        end if;
    end process check;

end architecture sim;
