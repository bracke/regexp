--  Platform adapter for exact ASCII byte-range runs used by specialised
--  regexp executors.
package Regexp_Native_Search with Pure, SPARK_Mode => Off is
   function AVX2_Available return Boolean;

   procedure Find_ASCII_Run
     (Text : String;
      From : Positive;
      Low  : Character;
      High : Character;
      Minimum : Positive;
      Prefer_First : Boolean;
      Use_AVX2 : Boolean;
      Found : out Boolean;
      First : out Natural;
      Last  : out Natural;
      Inspected : out Natural)
     with Pre => From in Text'Range;
end Regexp_Native_Search;
