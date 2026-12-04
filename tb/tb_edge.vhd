--------------------------------------------------------------------------------
-- tb_edge.vhd
-- Corner cases that the 36-point sweep does not exercise:
--   * the four axis vectors and their exact angles
--   * the zero vector (angle is undefined, the core must not lock up)
--   * a near-full-scale radius, to check that the datapath cannot overflow
--   * a radius above 1.0 in Q2.14
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_edge is
    generic (
        N_UNITS : positive := 4;
        ITER    : positive := 16;
        SIZE    : positive := 16;
        FULL_CIRCLE : boolean := true);
end entity tb_edge;


architecture sim of tb_edge is

    constant CLK_PERIOD : time := 20 ns;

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

begin

    clk <= not clk after CLK_PERIOD/2;

    dut : entity work.cordic_folded
        generic map (SIZE => SIZE, ITER => ITER, N_UNITS => N_UNITS,
                     FULL_CIRCLE => FULL_CIRCLE)
        port map (clk => clk, rst => rst, start => start,
                  x_i => x_i, y_i => y_i, z_i => z_i,
                  x_o => x_o, y_o => y_o, z_o => z_o, done => done);

    stim : process
        procedure run_vec (constant xv, yv : integer; constant label_s : string) is
            variable l : line;
        begin
            wait until rising_edge(clk);
            start <= '1';
            x_i <= to_signed(xv, SIZE);
            y_i <= to_signed(yv, SIZE);
            z_i <= (others => '0');
            wait until rising_edge(clk);
            start <= '0';
            wait until done = '1';
            wait for 1 ns;
            write(l, label_s & "  x=" & integer'image(xv) & " y=" & integer'image(yv) &
                     " -> mag=" & integer'image(to_integer(x_o)) &
                     " ang_lsb=" & integer'image(to_integer(z_o)) &
                     " ang_deg=" & real'image(real(to_integer(z_o)) * 360.0 / real(2**SIZE)));
            writeline(output, l);
            wait until rising_edge(clk);
            wait until rising_edge(clk);
        end procedure;
    begin
        rst <= '1';
        wait for 5.5 * CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);

        report "--- axes and degenerate inputs ---" severity note;
        run_vec(1000,    0, "AXIS +x");
        run_vec(-1000,   0, "AXIS -x");
        run_vec(0,    1000, "AXIS +y");
        run_vec(0,   -1000, "AXIS -y");
        run_vec(0,       0, "ZERO    ");
        run_vec(16000,   0, "BIG  +x ");
        run_vec(-16000,  0, "BIG  -x ");
        run_vec(11314, 11314, "BIG  45d");
        run_vec(20000,   0, "OVER +x ");
        run_vec(1,       0, "TINY  +x");

        report "--- resolution floor: radius sweep at 30 degrees ---" severity note;
        run_vec(10,     6, "R=10    ");
        run_vec(25,    14, "R=25    ");
        run_vec(50,    29, "R=50    ");
        run_vec(100,   58, "R=100   ");
        run_vec(500,  289, "R=500   ");

        report "--- edge cases finished ---" severity note;
        std.env.finish;
    end process stim;

end architecture sim;
