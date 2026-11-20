--  Generated from regex-syntax 0.8.11 (Unicode 16.0.0).  Do not edit.
package Regexp_Unicode_Properties
  with Pure
is
   Max_Code_Point : constant := 16#10FFFF#;
   subtype Code_Point is Natural range 0 .. Max_Code_Point;

   type Property_Id is range 0 .. 520;
   No_Property : constant Property_Id := 0;
   Word_Property : constant Property_Id := 515;
   Space_Property : constant Property_Id := 516;
   Digit_Property : constant Property_Id := 517;

   function Resolve
     (Query    : String;
      Property : out Property_Id;
      Negated  : out Boolean) return Boolean;
   --  Resolve every Unicode property spelling accepted by regex-syntax
   --  0.8.11.  Query may use =, :, or != between a property and its value.

   function Matches (Property : Property_Id; Value : Code_Point) return Boolean;
   function Is_Word (Value : Code_Point) return Boolean;
end Regexp_Unicode_Properties;
