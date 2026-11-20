with AUnit.Assertions;

with Regexp;
with Regexp_Tests.Support;

package body Regexp_Tests.Focused_Tests is
   use AUnit.Assertions;
   use Regexp;
   use Regexp_Tests.Support;

   procedure Test_Default_Limits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Limit (Default_Max_Pattern_Length, 1_024, "focused pattern limit");
      Check_Limit (Default_Max_States, 2_048, "focused state limit");
      Check_Limit (Default_Max_Steps, 1_000_000, "focused step limit");
   end Test_Default_Limits;

   procedure Test_Literal_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Compile ("abc", Compile_Ok, "focused literal compile");
   end Test_Literal_Compile;

   procedure Test_Invalid_Escape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Compile_Error ("\x", Invalid_Escape, 2, "focused invalid escape");
   end Test_Invalid_Escape;

   procedure Test_Literal_Find (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Match ("abc", "xxabcxx", Match_Ok, "focused literal find", 3, 5);
   end Test_Literal_Find;

   procedure Test_Anchor_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Match ("^abc$", "abc", Match_Ok, "focused anchored match", 1, 3);
   end Test_Anchor_Match;

   procedure Test_Character_Class (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Match ("[a-c]+", "xxbca", Match_Ok, "focused class match", 3, 5);
   end Test_Character_Class;

   procedure Test_Whole_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check_Match
        ("cat",
         "a cat b",
         Match_Ok,
         "focused whole word",
         3,
         5,
         Options => (Whole_Word => True, others => <>));
   end Test_Whole_Word;

   procedure Test_Find_From (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Compiled : constant Compile_Result := Compile ("abc");
      Found    : constant Match_Result := Find_From (Compiled.Expression, "xxabcxx", 3);
   begin
      Assert (Found.Status = Match_Ok, "focused find from status");
      Assert (Found.First = 3, "focused find from first");
      Assert (Found.Last = 5, "focused find from last");
   end Test_Find_From;

   procedure Test_Invalid_Regexp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Invalid : Regexp.Regexp;
      Found   : constant Match_Result := Find_First (Invalid, "abc");
   begin
      Assert (Found.Status = Invalid_Regexp, "focused invalid regexp status");
   end Test_Invalid_Regexp;

   procedure Test_Step_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Compiled : constant Compile_Result := Compile ("z");
      Found    : constant Match_Result := Find_First
        (Compiled.Expression, "aaaaaaaa", (Max_Steps => 4, others => <>));
   begin
      Assert (Found.Status = Match_Limit_Exceeded, "focused step limit status");
      Assert (Found.Steps_Used = 4, "focused step limit count");
   end Test_Step_Limit;

   --  UTF-8 code-point matching (Character_Mode => UTF_8_Mode). Multibyte
   --  literals are built from explicit bytes so the source encoding cannot fold
   --  them to Latin-1. Offsets are byte offsets. é=C3 A9, α=CE B1, δ=CE B4,
   --  ω=CF 89.
   procedure Test_Utf8_Codepoints (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Alpha   : constant String := Character'Val (16#CE#) & Character'Val (16#B1#);
      Delta_C : constant String := Character'Val (16#CE#) & Character'Val (16#B4#);
      Omega   : constant String := Character'Val (16#CF#) & Character'Val (16#89#);
   begin
      --  "." matches one whole code point (byte offsets 1 .. 2).
      Check_Match_Utf8 ("^.$", E_Acute, Match_Ok, "utf8 dot one codepoint", 1, 2);
      --  A quantifier counts code points: two dots over a two-code-point string.
      Check_Match_Utf8 ("^..$", E_Acute & E_Acute, Match_Ok, "utf8 dot quantifier", 1, 4);
      --  A positive code-point range: [α-ω] matches δ.
      Check_Match_Utf8 ("[" & Alpha & "-" & Omega & "]", Delta_C, Match_Ok,
                        "utf8 codepoint range", 1, 2);
      --  A negated class matches a whole multibyte code point.
      Check_Match_Utf8 ("[^a]", E_Acute, Match_Ok, "utf8 negated class", 1, 2);
      --  A multibyte literal matches its own code point.
      Check_Match_Utf8 (E_Acute, "x" & E_Acute & "y", Match_Ok, "utf8 literal", 2, 3);
      --  An ASCII letter is not in the Greek range.
      Check_Match_Utf8 ("[" & Alpha & "-" & Omega & "]", "x", No_Match, "utf8 range excludes ascii");
   end Test_Utf8_Codepoints;

   procedure Test_Utf8_Compile_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Compiled : constant Compile_Result := Compile_Anchored (".", Character_Mode => UTF_8_Mode);
      Found    : constant Match_Result := Matches_Entire (Compiled.Expression, E_Acute, UTF_8_Options);
   begin
      Assert (Compiled.Status = Compile_Ok, "utf8 compile helper status");
      Assert (Found.Status = Match_Ok, "utf8 compile helper matches one codepoint");
      Assert (Found.First = 1 and then Found.Last = 2, "utf8 compile helper preserves byte offsets");
   end Test_Utf8_Compile_Helper;

   procedure Test_Utf8_Zero_Length_Progression (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Compiled : constant Compile_Result := Compile ("(?:)", Character_Mode => UTF_8_Mode);
      Options  : constant Match_Options := (Case_Sensitive => True, Character_Mode => UTF_8_Mode, others => <>);
      Cursor   : Match_Cursor;
      Found    : Match_Result;
      Summary  : Find_All_Summary_Result;
   begin
      Assert (Compiled.Status = Compile_Ok, "utf8 zero-length compile status");

      Start (Cursor, Compiled.Expression, Options => Options);
      Next (Cursor, E_Acute, Found);
      Assert
        (Found.Status = Match_Ok and then Found.First = 1 and then Found.Last = 0,
         "utf8 zero-length cursor starts before codepoint");
      Next (Cursor, E_Acute, Found);
      Assert
        (Found.Status = Match_Ok and then Found.First = 3 and then Found.Last = 2,
         "utf8 zero-length cursor advances by one codepoint");
      Next (Cursor, E_Acute, Found);
      Assert (Found.Status = No_Match, "utf8 zero-length cursor terminates");

      Summary := Find_All_Summary (Compiled.Expression, E_Acute, Options);
      Assert
        (Summary.Status = Find_All_Ok and then Summary.Count = 2,
         "utf8 zero-length summary counts codepoint boundaries");
   end Test_Utf8_Zero_Length_Progression;

   procedure Test_Unicode_Simple_Case_Folding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Greek_Upper : constant String := Character'Val (16#CE#) & Character'Val (16#91#);
      Greek_Lower : constant String := Character'Val (16#CE#) & Character'Val (16#B1#);
      Kelvin      : constant String :=
        Character'Val (16#E2#) & Character'Val (16#84#) & Character'Val (16#AA#);
      Long_S      : constant String := Character'Val (16#C5#) & Character'Val (16#BF#);
      Micro       : constant String := Character'Val (16#C2#) & Character'Val (16#B5#);
      Greek_Mu    : constant String := Character'Val (16#CE#) & Character'Val (16#9C#);
      Deseret_Upper : constant String :=
        Character'Val (16#F0#) & Character'Val (16#90#) & Character'Val (16#90#) & Character'Val (16#80#);
      Deseret_Lower : constant String :=
        Character'Val (16#F0#) & Character'Val (16#90#) & Character'Val (16#90#) & Character'Val (16#A8#);
      Sharp_S : constant String := Character'Val (16#C3#) & Character'Val (16#9F#);
      Options : constant Match_Options :=
        (Case_Sensitive => False, Character_Mode => UTF_8_Mode, others => <>);

      procedure Check
        (Pattern : String;
         Text    : String;
         Status  : Match_Status;
         Name    : String)
      is
         Compiled : constant Compile_Result := Compile (Pattern, Character_Mode => UTF_8_Mode);
         Found    : Match_Result;
      begin
         Assert (Compiled.Status = Compile_Ok, Name & " compile");
         Found := Find_First (Compiled.Expression, Text, Options);
         Assert (Found.Status = Status, Name & " status");
      end Check;
   begin
      Check (Greek_Upper, Greek_Lower, Match_Ok, "unicode Greek fold");
      Check ("K", Kelvin, Match_Ok, "unicode Kelvin fold");
      Check ("[K]", Kelvin, Match_Ok, "unicode class fold");
      Check ("S", Long_S, Match_Ok, "unicode long s fold");
      Check (Micro, Greek_Mu, Match_Ok, "unicode micro sign fold");
      Check (Deseret_Upper, Deseret_Lower, Match_Ok, "unicode astral fold");
      Check ("ss", Sharp_S, No_Match, "unicode fold remains simple");
      Check ("(?i:K)", Kelvin, Match_Ok, "unicode scoped fold");
      Check ("(K)\1", "K" & Kelvin, Match_Ok, "unicode backreference fold");

      Assert (Contains_Uppercase (Greek_Upper), "Unicode smart-case sees Greek uppercase");
      Assert (not Contains_Uppercase (Greek_Lower), "Unicode smart-case ignores Greek lowercase");
      Assert (Contains_Uppercase (Deseret_Upper), "Unicode smart-case sees astral uppercase");
      Assert (not Contains_Uppercase (Deseret_Lower), "Unicode smart-case ignores astral lowercase");
   end Test_Unicode_Simple_Case_Folding;

   procedure Test_Unicode_Word_And_Properties (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Alpha_Upper : constant String := Character'Val (16#CE#) & Character'Val (16#91#);
      Alpha_Lower : constant String := Character'Val (16#CE#) & Character'Val (16#B1#);
      Hiragana_A  : constant String := Character'Val (16#E3#) & Character'Val (16#81#) & Character'Val (16#82#);
      Combining_Acute : constant String := Character'Val (16#CC#) & Character'Val (16#81#);
      Emoji : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);

      procedure Check
        (Pattern : String;
         Text    : String;
         Status  : Match_Status;
         Name    : String)
      is
         Compiled : constant Compile_Result := Compile (Pattern, Character_Mode => UTF_8_Mode);
         Found    : Match_Result;
         Options  : constant Match_Options :=
           (Case_Sensitive => True, Character_Mode => UTF_8_Mode, others => <>);
      begin
         Assert (Compiled.Status = Compile_Ok, Name & " compile");
         Found := Find_First (Compiled.Expression, Text, Options);
         Assert (Found.Status = Status, Name & " status");
      end Check;
   begin
      Check ("^\w+$", Alpha_Lower & Combining_Acute, Match_Ok, "Unicode word class");
      Check ("\b" & Alpha_Lower & "\b", " " & Alpha_Lower & " ", Match_Ok, "Unicode word boundary");
      Check ("\pL", Alpha_Lower, Match_Ok, "one-letter general category");
      Check ("\p{Lu}", Alpha_Upper, Match_Ok, "general category alias");
      Check ("\p{General_Category=Lowercase_Letter}", Alpha_Lower, Match_Ok,
             "general category named value");
      Check ("\p{Greek}", Alpha_Lower, Match_Ok, "script binary form");
      Check ("\p{scx:Hira}", Hiragana_A, Match_Ok, "script extension value");
      Check ("\p{Grapheme_Cluster_Break=Extend}", Combining_Acute, Match_Ok,
             "grapheme break value");
      Check ("\p{Word_Break=ALetter}", Alpha_Lower, Match_Ok, "word break value");
      Check ("\p{Sentence_Break=Upper}", "A", Match_Ok, "sentence break value");
      Check ("\p{Age=V1_1}", "A", Match_Ok, "age value");
      Check ("\p{Any}", Emoji, Match_Ok, "special Any property");
      Check ("\p{ASCII}", "A", Match_Ok, "special ASCII property");
      Check ("\p{Assigned}", Alpha_Lower, Match_Ok, "special Assigned property");
      Check ("\p{White Space}", " ", Match_Ok, "loose binary property alias");
      Check ("\p{Emoji}", Emoji, Match_Ok, "binary Emoji property");
      Check ("[\p{Greek}&&[\p{Lu}]]", Alpha_Upper, Match_Ok, "property intersection");
      Check ("[\p{Greek}--[\p{Lu}]]", Alpha_Lower, Match_Ok, "property subtraction");
      Check ("\P{Greek}", Alpha_Lower, No_Match, "negated property");
      Check ("\p{gc!=Lu}", Alpha_Lower, Match_Ok, "not-equal property value");
   end Test_Unicode_Word_And_Properties;

   procedure Test_Invalid_Utf8_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Invalid : constant String := "A" & Character'Val (16#FF#) & "B";
      Dot     : constant Compile_Result := Compile (".", Character_Mode => UTF_8_Mode);
      Letter  : constant Compile_Result := Compile ("B", Character_Mode => UTF_8_Mode);
      Word    : constant Compile_Result := Compile ("\w", Character_Mode => UTF_8_Mode);
      Summary : Find_All_Summary_Result;
      Found   : Match_Result;
   begin
      Assert (Dot.Status = Compile_Ok and then Letter.Status = Compile_Ok and then Word.Status = Compile_Ok,
              "invalid UTF-8 fixtures compile");
      Summary := Find_All_Summary (Dot.Expression, Invalid, UTF_8_Options);
      Assert
        (Summary.Status = Find_All_Ok and then Summary.Count = 2,
         "Unicode dot skips an invalid byte but continues searching, count" & Natural'Image (Summary.Count));
      Found := Find_First (Letter.Expression, Invalid, UTF_8_Options);
      Assert
        (Found.Status = Match_Ok and then Found.First = 3 and then Found.Last = 3,
         "search resumes after an invalid byte with byte offsets intact");
      Summary := Find_All_Summary (Word.Expression, Invalid, UTF_8_Options);
      Assert
        (Summary.Status = Find_All_Ok and then Summary.Count = 2,
         "Unicode word class treats an invalid byte as a non-word separator");
   end Test_Invalid_Utf8_Search;

   procedure Test_Scoped_Character_Modes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Invalid : constant Character := Character'Val (16#FF#);

      procedure Check
        (Pattern : String;
         Text    : String;
         First   : Natural;
         Last    : Natural;
         Name    : String)
      is
         Compiled : constant Compile_Result := Compile (Pattern, Character_Mode => UTF_8_Mode);
         Found    : Match_Result;
      begin
         Assert (Compiled.Status = Compile_Ok, Name & " compile");
         Found := Find_First (Compiled.Expression, Text, UTF_8_Options);
         Assert
           (Found.Status = Match_Ok and then Found.First = First and then Found.Last = Last,
            Name & " match and byte offsets");
      end Check;
   begin
      Check ("(?-u:.)(?u:.)", Invalid & E_Acute, 1, 3, "byte then Unicode scopes");
      Check
        ("a(?-u:.)(?u:" & E_Acute & ")b",
         "x" & "a" & Invalid & E_Acute & "b" & "y",
         2,
         6,
         "nested byte and Unicode scopes");
      Check
        ("(?-u:a(?u:" & E_Acute & ")b)",
         "a" & E_Acute & "b",
         1,
         4,
         "Unicode scope restores byte parent");
   end Test_Scoped_Character_Modes;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Regexp focused regression tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Default_Limits'Access), "Focused default limits");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Literal_Compile'Access), "Focused literal compile");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Invalid_Escape'Access), "Focused invalid escape");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Literal_Find'Access), "Focused literal find");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Anchor_Match'Access), "Focused anchors");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Character_Class'Access),
         "Focused character class");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Whole_Word'Access), "Focused whole word");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Find_From'Access), "Focused find from");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Invalid_Regexp'Access), "Focused invalid regexp");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Step_Limit'Access), "Focused step limit");
      Register_Routine (T, AUnit.Test_Cases.Test_Routine'(Test_Utf8_Codepoints'Access), "Focused UTF-8 codepoints");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Utf8_Compile_Helper'Access),
         "Focused UTF-8 compile helper");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Utf8_Zero_Length_Progression'Access),
         "Focused UTF-8 zero-length progression");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Unicode_Simple_Case_Folding'Access),
         "Focused Unicode simple case folding");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Unicode_Word_And_Properties'Access),
         "Focused Unicode word and properties");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Invalid_Utf8_Search'Access),
         "Focused invalid UTF-8 search");
      Register_Routine
        (T,
         AUnit.Test_Cases.Test_Routine'(Test_Scoped_Character_Modes'Access),
         "Focused scoped character modes");
   end Register_Tests;
end Regexp_Tests.Focused_Tests;
