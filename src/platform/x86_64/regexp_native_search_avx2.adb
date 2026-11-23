with Interfaces;
with Interfaces.C;
with System;
with System.Machine_Code;

package body Regexp_Native_Search_AVX2 is
   type Byte_Vector is array (Natural range 0 .. 31) of Interfaces.Integer_8;
   for Byte_Vector'Alignment use 32;
   pragma Machine_Attribute (Byte_Vector, "vector_type");
   pragma Machine_Attribute (Byte_Vector, "may_alias");

   function Trailing_Zeros (Value : Interfaces.Unsigned_32) return Interfaces.C.int
     with Import,
          Convention => Intrinsic,
          External_Name => "__builtin_ctz";

   function Trailing_Zeros (Value : Interfaces.Unsigned_64) return Interfaces.C.int
     with Import,
          Convention => Intrinsic,
          External_Name => "__builtin_ctzll";

   Digit_Zero : constant Byte_Vector := [others => Interfaces.Integer_8 (Character'Pos ('0'))];
   Digit_Nine : constant Byte_Vector := [others => 9];

   function Digit_Mask (Source : System.Address) return Interfaces.Unsigned_32
     with Inline_Always;

   function Digit_Mask (Source : System.Address) return Interfaces.Unsigned_32 is
      Values  : Byte_Vector;
      Capped  : Byte_Vector;
      Result  : Interfaces.Unsigned_32;
   begin
      System.Machine_Code.Asm
        ("vmovdqu (%3), %0" & ASCII.LF
         & "vpsubb %4, %0, %0" & ASCII.LF
         & "vpminub %5, %0, %1" & ASCII.LF
         & "vpcmpeqb %1, %0, %0" & ASCII.LF
         & "vpmovmskb %0, %2",
         Outputs =>
           [Byte_Vector'Asm_Output ("=&x", Values),
            Byte_Vector'Asm_Output ("=&x", Capped),
            Interfaces.Unsigned_32'Asm_Output ("=r", Result)],
         Inputs =>
           [System.Address'Asm_Input ("r", Source),
            Byte_Vector'Asm_Input ("m", Digit_Zero),
            Byte_Vector'Asm_Input ("m", Digit_Nine)],
         Volatile => True);
      return Result;
   end Digit_Mask;

   generic
      Minimum : Positive;
   procedure Find_ASCII_Run_Exact
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural);

   procedure Find_ASCII_Run_Exact
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural)
   is
      pragma Suppress (All_Checks);
      use type Interfaces.Unsigned_32;

      Position : Natural := From;
      Run      : Natural := 0;

      procedure Consume (Value : Character; Stop : out Boolean);

      procedure Consume (Value : Character; Stop : out Boolean) is
      begin
         Stop := False;
         Inspected := Inspected + 1;
         if Value in Low .. High then
            if Run = 0 then
               First := Position;
            end if;
            Run := Run + 1;
            Last := Position;
            if Prefer_First and then Run >= Minimum then
               Found := True;
               Stop := True;
            end if;
         elsif Run >= Minimum then
            Found := True;
            Stop := True;
         else
            Run := 0;
            First := 0;
            Last := 0;
         end if;
      end Consume;
   begin
      Found := False;
      First := 0;
      Last := 0;
      Inspected := 0;

      while Text'Last - Position >= 31 loop
         declare
            Block_Last : constant Natural := Position + 31;
            Mask : constant Interfaces.Unsigned_32 := Digit_Mask (Text (Position)'Address);
            Candidate : constant Interfaces.Unsigned_32 :=
              (case Minimum is
                  when 1 => Mask,
                  when 2 => Mask and Interfaces.Shift_Right (Mask, 1),
                  when others =>
                    Mask
                    and Interfaces.Shift_Right (Mask, 1)
                    and Interfaces.Shift_Right (Mask, 2));
            Boundary_Match : constant Boolean :=
              Run >= Minimum
              or else (Minimum = 2 and then Run = 1 and then (Mask and 1) = 1)
              or else (Minimum = 3 and then Run = 1 and then (Mask and 3) = 3)
              or else (Minimum = 3 and then Run = 2 and then (Mask and 1) = 1);
         begin
            if Candidate /= 0 or else Boundary_Match then
               if Boundary_Match then
                  declare
                     Leading : constant Natural :=
                       (if Mask = Interfaces.Unsigned_32'Last
                        then 32
                        else Natural (Trailing_Zeros (not Mask)));
                  begin
                     if Leading = 0 then
                        Inspected := Inspected + 1;
                        Found := Run >= Minimum;
                        return;
                     end if;
                     if Prefer_First then
                        Inspected := Inspected + Minimum - Run;
                        Last := Position + Minimum - Run - 1;
                        Found := True;
                        return;
                     end if;
                     Run := Run + Leading;
                     Last := Position + Leading - 1;
                     Inspected := Inspected + Leading;
                     if Leading < 32 then
                        Inspected := Inspected + 1;
                        Found := True;
                        return;
                     end if;
                     Position := Position + 32;
                  end;
               else
                  declare
                     Offset : constant Natural := Natural (Trailing_Zeros (Candidate));
                     Shifted : constant Interfaces.Unsigned_32 := Interfaces.Shift_Right (Mask, Offset);
                     Length : constant Natural :=
                       (if Shifted = Interfaces.Unsigned_32'Last
                        then 32
                        else Natural (Trailing_Zeros (not Shifted)));
                  begin
                     First := Position + Offset;
                     if Prefer_First then
                        Last := First + Minimum - 1;
                        Inspected := Inspected + Offset + Minimum;
                        Found := True;
                        return;
                     end if;
                     Last := First + Length - 1;
                     Run := Length;
                     Inspected := Inspected + Offset + Length;
                     if Offset + Length < 32 then
                        Inspected := Inspected + 1;
                        Found := True;
                        return;
                     end if;
                     Position := Block_Last + 1;
                  end;
               end if;
            else
               Inspected := Inspected + 32;
               if Minimum = 3 and then (Mask and 16#C000_0000#) = 16#C000_0000# then
                  Run := 2;
                  First := Position + 30;
                  Last := Position + 31;
               elsif Minimum >= 2 and then (Mask and 16#8000_0000#) /= 0 then
                  Run := 1;
                  First := Position + 31;
                  Last := Position + 31;
               else
                  Run := 0;
                  First := 0;
                  Last := 0;
               end if;
               Position := Position + 32;
            end if;
         end;
      end loop;

      while Position <= Text'Last loop
         declare
            Stop : Boolean;
         begin
            Consume (Text (Position), Stop);
            exit when Stop;
         end;
         Position := Position + 1;
      end loop;
      if not Found then
         Found := Run >= Minimum;
      end if;
   end Find_ASCII_Run_Exact;

   procedure Exact_Run_1 is new Find_ASCII_Run_Exact (Minimum => 1);
   procedure Exact_Run_2 is new Find_ASCII_Run_Exact (Minimum => 2);
   procedure Exact_Run_3 is new Find_ASCII_Run_Exact (Minimum => 3);

   procedure Fast_Run_3
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural)
   is
      use type Interfaces.Unsigned_64;
      subtype U64 is Interfaces.Unsigned_64;
      Position : Natural := From;
      Run      : Natural := 0;

      procedure Finish_From (Start : Positive; Counted : Natural);

      procedure Finish_From (Start : Positive; Counted : Natural) is
         Local_Inspected : Natural;
      begin
         Exact_Run_3
           (Text, Start, Low, High, Prefer_First, Found, First, Last, Local_Inspected);
         Inspected := Inspected - Counted + Local_Inspected;
      end Finish_From;
   begin
      Found := False;
      First := 0;
      Last := 0;
      Inspected := 0;
      while Position <= Text'Last and then Text'Last - Position >= 63 loop
         declare
            Low_Mask : constant U64 := U64 (Digit_Mask (Text (Position)'Address));
            High_Mask : constant U64 := U64 (Digit_Mask (Text (Position + 32)'Address));
            Mask : constant U64 := Low_Mask or Interfaces.Shift_Left (High_Mask, 32);
            Candidate : constant U64 :=
              Mask and Interfaces.Shift_Right (Mask, 1) and Interfaces.Shift_Right (Mask, 2);
            Crosses_Boundary : constant Boolean :=
              (Run = 1 and then (Mask and 3) = 3)
              or else (Run = 2 and then (Mask and 1) = 1);
         begin
            if Crosses_Boundary then
               Finish_From (Positive (First), Run);
               return;
            elsif Candidate /= 0 then
               declare
                  Offset : constant Natural := Natural (Trailing_Zeros (Candidate));
               begin
                  Inspected := Inspected + Offset;
                  Finish_From (Positive (Position + Offset), 0);
                  return;
               end;
            end if;
            Inspected := Inspected + 64;
            if (Mask and 16#C000_0000_0000_0000#) = 16#C000_0000_0000_0000# then
               Run := 2;
               First := Position + 62;
            elsif (Mask and 16#8000_0000_0000_0000#) /= 0 then
               Run := 1;
               First := Position + 63;
            else
               Run := 0;
               First := 0;
            end if;
            Position := Position + 64;
         end;
      end loop;
      if Run > 0 then
         Finish_From (Positive (First), Run);
      elsif Position <= Text'Last then
         Finish_From (Positive (Position), 0);
      end if;
   end Fast_Run_3;

   procedure Find_Run_1
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural) is
   begin
      Exact_Run_1 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
   end Find_Run_1;

   procedure Find_Run_2
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural) is
   begin
      Exact_Run_2 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
   end Find_Run_2;

   procedure Find_Run_3
     (Text         : String;
      From         : Positive;
      Low          : Character;
      High         : Character;
      Prefer_First : Boolean;
      Found        : out Boolean;
      First        : out Natural;
      Last         : out Natural;
      Inspected    : out Natural) is
   begin
      Fast_Run_3 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
   end Find_Run_3;
end Regexp_Native_Search_AVX2;
