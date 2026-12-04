--------------------------------------------------------------------------------
-- cordic_pkg.vhd
-- Shared constants and the arctan lookup table for the CORDIC cores.
--
-- Angle representation used everywhere in this project:
--     one full turn (360 degrees) == 2**SIZE
-- so for SIZE = 16 the angle LSB is 0.00549 degrees.
--
-- Vector representation:
--     1.0 == 2**SIZE in the x/y words (Q2.14 for SIZE = 16).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

package cordic_pkg is

    -- atan(2^-index) in the angle scale defined above, as a plain integer
    function atan_int (size : positive; index : natural) return integer;

end package cordic_pkg;


package body cordic_pkg is

    function atan_int (size : positive; index : natural) return integer is
    begin
        return integer(round(arctan(2.0 ** (-index)) / (2.0 * MATH_PI) * (2.0 ** size)));
    end function atan_int;

end package body cordic_pkg;
