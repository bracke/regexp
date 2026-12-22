--  Platform adapter for exact ASCII byte-range runs used by specialised
--  regexp executors.
--
--  The specification is in SPARK so the proved regexp body can call it; the
--  platform bodies (CPUID, SIMD intrinsics, address overlays) are not, and
--  carry SPARK_Mode => Off. Callers therefore assume nothing about Found,
--  First, Last or Inspected beyond their types.
package Regexp_Native_Search with Pure, SPARK_Mode => On is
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
     with Pre => From in Text'Range,
          Always_Terminates;
end Regexp_Native_Search;
