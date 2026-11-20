--  Generated from regex-syntax 0.8.11 (Unicode 16.0.0).  Do not edit.
package Regexp_Unicode_Case
  with Pure,
       SPARK_Mode => On
is
   Max_Code_Point : constant := 16#10FFFF#;
   subtype Code_Point is Natural range 0 .. Max_Code_Point;

   Max_Equivalents : constant := 3;
   type Equivalent_Array is array (Positive range 1 .. Max_Equivalents) of Code_Point;

   procedure Equivalents
     (Value  : Code_Point;
      Result : out Equivalent_Array;
      Count  : out Natural)
     with Post => Count <= Max_Equivalents;

   function Is_Uppercase (Value : Code_Point) return Boolean;
end Regexp_Unicode_Case;
