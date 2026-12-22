package body Regexp_Native_Search with SPARK_Mode => Off is
   function AVX2_Available return Boolean is
     (False);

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
   is
      pragma Unreferenced (Use_AVX2);
      Run : Natural := 0;
   begin
      Found := False;
      First := 0;
      Last := 0;
      Inspected := 0;
      for Position in From .. Text'Last loop
         Inspected := Inspected + 1;
         if Text (Position) in Low .. High then
            if Run = 0 then
               First := Position;
            end if;
            Run := Run + 1;
            Last := Position;
            if Prefer_First and then Run >= Minimum then
               Found := True;
               return;
            end if;
         elsif Run >= Minimum then
            Found := True;
            return;
         else
            Run := 0;
            First := 0;
            Last := 0;
         end if;
      end loop;
      Found := Run >= Minimum;
   end Find_ASCII_Run;
end Regexp_Native_Search;
