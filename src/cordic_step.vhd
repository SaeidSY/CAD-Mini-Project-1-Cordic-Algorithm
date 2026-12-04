--------------------------------------------------------------------------------
-- cordic_step.vhd
-- One CORDIC iteration: a single unrolled micro-rotation.
--
-- The shift amount is an input, so the same block can be used two ways:
--   * folded  : shift changes every pass  -> variable shifter + ROM lookup
--   * unrolled: shift is a constant       -> the synthesiser turns it into
--                                            fixed wiring and folds the adders
--
-- This project uses the vectoring mode: each step rotates until y reaches
-- zero, and z accumulates the angle of the input vector. Rotation mode (cos/sin
-- generation) differs only in the direction test: it compares z with zero
-- instead of y.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cordic_step is
    generic (
        SIZE       : positive := 16;
        SHIFT_BITS : positive := 5);
    port (
        x_i, y_i : in  signed(SIZE downto 0);      -- one guard bit
        z_i      : in  signed(SIZE-1 downto 0);    -- remaining angle
        atan_i   : in  signed(SIZE-1 downto 0);    -- atan(2^-i)
        shift_i  : in  unsigned(SHIFT_BITS-1 downto 0);
        x_o, y_o : out signed(SIZE downto 0);
        z_o      : out signed(SIZE-1 downto 0));
end entity cordic_step;


architecture comb of cordic_step is
    signal sh  : natural range 0 to SIZE-1;
    signal dir : std_logic;
begin

    -- guard against an out-of-range shift index during elaboration
    sh <= to_integer(shift_i) when shift_i < to_unsigned(SIZE, SHIFT_BITS)
          else SIZE-1;

    -- dir = '1' means "rotate clockwise"; y is driven towards zero
    dir <= '1' when y_i >= 0 else '0';

    x_o <= x_i + shift_right(y_i, sh) when dir = '1'
           else x_i - shift_right(y_i, sh);
    y_o <= y_i - shift_right(x_i, sh) when dir = '1'
           else y_i + shift_right(x_i, sh);
    z_o <= z_i + atan_i when dir = '1'
           else z_i - atan_i;

end architecture comb;
