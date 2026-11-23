--  AVX2 implementation isolated in its own compilation unit so the baseline
--  x86-64 body remains safe to load on processors without AVX2.
package Regexp_Native_Search_AVX2 with Pure is
   procedure Find_Run_1
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural)
     with Pre => Low = '0' and then High = '9', Inline_Always;

   procedure Find_Run_2
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural)
     with Pre => Low = '0' and then High = '9', Inline_Always;

   procedure Find_Run_3
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural)
     with Pre => Low = '0' and then High = '9', Inline_Always;
end Regexp_Native_Search_AVX2;
