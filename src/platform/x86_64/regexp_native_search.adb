with Interfaces;
with Interfaces.C;
with Regexp_Native_Search_AVX2;
with System.Machine_Code;
with System.Storage_Elements;

package body Regexp_Native_Search with SPARK_Mode => Off is
   type Byte_Vector is array (Natural range 0 .. 15) of Interfaces.Integer_8;
   for Byte_Vector'Alignment use 16;
   pragma Machine_Attribute (Byte_Vector, "vector_type");
   pragma Machine_Attribute (Byte_Vector, "may_alias");

   function Compare_Greater (Left, Right : Byte_Vector) return Byte_Vector
     with Import,
          Convention => Intrinsic,
          External_Name => "__builtin_ia32_pcmpgtb128",
          Pure_Function;

   function Move_Mask (Value : Byte_Vector) return Interfaces.C.int
     with Import,
          Convention => Intrinsic,
          External_Name => "__builtin_ia32_pmovmskb128",
          Pure_Function;

   Digit_Lower_Bound : constant Byte_Vector := [others => Interfaces.Integer_8 (Character'Pos ('0') - 1)];
   Digit_Upper_Bound : constant Byte_Vector := [others => Interfaces.Integer_8 (Character'Pos ('9') + 1)];

   subtype U32 is Interfaces.Unsigned_32;

   procedure CPUID
     (Leaf, Subleaf : U32;
      A, B, C, D    : out U32)
   is
      Accumulator : U32 := Leaf;
      Counter     : U32 := Subleaf;
   begin
      System.Machine_Code.Asm
        ("cpuid",
         Outputs =>
           [U32'Asm_Output ("+a", Accumulator),
            U32'Asm_Output ("=b", B),
            U32'Asm_Output ("+c", Counter),
            U32'Asm_Output ("=d", D)],
         Volatile => True);
      A := Accumulator;
      C := Counter;
   end CPUID;

   function Extended_State return U32 is
      Low, High : U32;
   begin
      System.Machine_Code.Asm
        ("xgetbv",
         Outputs =>
           [U32'Asm_Output ("=a", Low),
            U32'Asm_Output ("=d", High)],
         Inputs => [U32'Asm_Input ("c", 0)],
         Volatile => True);
      return Low;
   end Extended_State;

   function Detect_AVX2 return Boolean is
      use type Interfaces.Unsigned_32;
      A, B, C, D : U32;
   begin
      CPUID (0, 0, A, B, C, D);
      if A < 7 then
         return False;
      end if;
      CPUID (1, 0, A, B, C, D);
      if (C and 16#1C00_0000#) /= 16#1C00_0000#
        or else (Extended_State and 16#0000_0006#) /= 16#0000_0006#
      then
         return False;
      end if;
      CPUID (7, 0, A, B, C, D);
      return (B and 16#0000_0020#) /= 0;
   exception
      when others =>
         return False;
   end Detect_AVX2;

   function AVX2_Available return Boolean is
     (Detect_AVX2);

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
      pragma Suppress (All_Checks);
      use type Interfaces.Unsigned_32;
      use type System.Storage_Elements.Integer_Address;
      Position : Natural := From;
      Run : Natural := 0;
      --  Set when the vector probe has already moved past this block.
      Skipped : Boolean;
   begin
      if Low = '0' and then High = '9' and then Minimum <= 3 and then Use_AVX2 then
         case Minimum is
            when 1 =>
               Regexp_Native_Search_AVX2.Find_Run_1
                 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
            when 2 =>
               Regexp_Native_Search_AVX2.Find_Run_2
                 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
            when 3 =>
               Regexp_Native_Search_AVX2.Find_Run_3
                 (Text, From, Low, High, Prefer_First, Found, First, Last, Inspected);
            when others =>
               raise Program_Error;
         end case;
         return;
      end if;

      Found := False;
      First := 0;
      Last := 0;
      Inspected := 0;
      while Position <= Text'Last loop
         Skipped := False;
         if Low = '0'
           and then High = '9'
           and then Run = 0
           and then Text'Last - Position >= 15
           and then System.Storage_Elements.To_Integer (Text (Position)'Address) mod 16 = 0
         then
            declare
               Values : Byte_Vector;
               for Values'Address use Text (Position)'Address;
               pragma Import (Ada, Values);
               Lower : constant Interfaces.C.int :=
                 Move_Mask (Compare_Greater (Values, Digit_Lower_Bound));
               Upper : constant Interfaces.C.int :=
                 Move_Mask (Compare_Greater (Digit_Upper_Bound, Values));
               Mask : constant Interfaces.Unsigned_32 :=
                 Interfaces.Unsigned_32 (Lower) and Interfaces.Unsigned_32 (Upper);
            begin
               if Mask = 0 then
                  Position := Position + 16;
                  Inspected := Inspected + 16;
                  Skipped := True;
               elsif Minimum = 3 then
                  declare
                     Candidate : constant Interfaces.Unsigned_32 :=
                       Mask
                       and Interfaces.Shift_Right (Mask, 1)
                       and Interfaces.Shift_Right (Mask, 2);
                  begin
                     if Candidate /= 0 then
                        for Offset in 0 .. 13 loop
                           if (Candidate
                               and Interfaces.Shift_Left (Interfaces.Unsigned_32 (1), Offset)) /= 0
                           then
                              Position := Position + Offset;
                              Inspected := Inspected + Offset;
                              exit;
                           end if;
                        end loop;
                     elsif (Mask and 16#8000#) /= 0 then
                        if (Mask and 16#4000#) /= 0 then
                           Position := Position + 14;
                           Inspected := Inspected + 14;
                        else
                           Position := Position + 15;
                           Inspected := Inspected + 15;
                        end if;
                     else
                        Position := Position + 16;
                        Inspected := Inspected + 16;
                        Skipped := True;
                     end if;
                  end;
               end if;
            end;
         end if;

         if not Skipped then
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
            Position := Position + 1;
         end if;
      end loop;
      Found := Run >= Minimum;
   end Find_ASCII_Run;
end Regexp_Native_Search;
