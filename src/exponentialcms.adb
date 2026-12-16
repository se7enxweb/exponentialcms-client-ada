package body Exponentialcms is

   function Integer_Image (Value : Long_Long_Integer) return String is
      Text : constant String := Long_Long_Integer'Image (Value);
   begin
      if Text (Text'First) = ' ' then
         return Text (Text'First + 1 .. Text'Last);
      end if;
      return Text;
   end Integer_Image;

   function Kind_Name (V : JSON_Value) return String is
   begin
      case Kind (V) is
         when JSON_Null_Type    => return "null";
         when JSON_Boolean_Type => return "a boolean";
         when JSON_Int_Type     => return "an integer";
         when JSON_Float_Type   => return "a number";
         when JSON_String_Type  => return "a string";
         when JSON_Array_Type   => return "an array";
         when JSON_Object_Type  => return "an object";
      end case;
   end Kind_Name;

   procedure Mismatch (V : JSON_Value; Where : String; Wanted : String) with No_Return is
   begin
      raise Decode_Error with Where & ": " & Wanted & " is wanted, the answer has " & Kind_Name (V);
   end Mismatch;

   function Member (V : JSON_Value; Name : String) return JSON_Value is
   begin
      if Kind (V) = JSON_Object_Type and then Has_Field (V, Name) then
         return Get (V, Name);
      end if;
      return JSON_Null;
   end Member;

   procedure Expect_Object (V : JSON_Value; Where : String) is
   begin
      if Kind (V) /= JSON_Object_Type then
         Mismatch (V, Where, "an object");
      end if;
   end Expect_Object;

   procedure Expect_Array (V : JSON_Value; Where : String) is
   begin
      if Kind (V) /= JSON_Array_Type then
         Mismatch (V, Where, "an array");
      end if;
   end Expect_Array;

   function Decode_String (V : JSON_Value; Where : String) return Unbounded_String is
   begin
      if Kind (V) /= JSON_String_Type then
         Mismatch (V, Where, "a string");
      end if;
      return Get (V);
   end Decode_String;

   function Decode_Integer (V : JSON_Value; Where : String) return Long_Long_Integer is
   begin
      if Kind (V) /= JSON_Int_Type then
         Mismatch (V, Where, "an integer");
      end if;
      return Get (V);
   end Decode_Integer;

   function Decode_Float (V : JSON_Value; Where : String) return Long_Float is
   begin
      case Kind (V) is
         when JSON_Float_Type =>
            return Get_Long_Float (V);
         when JSON_Int_Type =>
            declare
               Whole : constant Long_Long_Integer := Get (V);
            begin
               return Long_Float (Whole);
            end;
         when others =>
            Mismatch (V, Where, "a number");
      end case;
   end Decode_Float;

   function Decode_Boolean (V : JSON_Value; Where : String) return Boolean is
   begin
      if Kind (V) /= JSON_Boolean_Type then
         Mismatch (V, Where, "a boolean");
      end if;
      return Get (V);
   end Decode_Boolean;

   function Decode_JSON (V : JSON_Value; Where : String) return JSON_Value is
      pragma Unreferenced (Where);
   begin
      return V;
   end Decode_JSON;

   function Decode_Optional_String (V : JSON_Value; Where : String) return Optional_String is
   begin
      if Kind (V) = JSON_Null_Type then
         return (Present => False);
      end if;
      return (Present => True, Value => Decode_String (V, Where));
   end Decode_Optional_String;

   function Decode_Optional_Integer (V : JSON_Value; Where : String) return Optional_Integer is
   begin
      if Kind (V) = JSON_Null_Type then
         return (Present => False);
      end if;
      return (Present => True, Value => Decode_Integer (V, Where));
   end Decode_Optional_Integer;

   function Decode_Optional_Float (V : JSON_Value; Where : String) return Optional_Float is
   begin
      if Kind (V) = JSON_Null_Type then
         return (Present => False);
      end if;
      return (Present => True, Value => Decode_Float (V, Where));
   end Decode_Optional_Float;

   function Decode_Optional_Boolean (V : JSON_Value; Where : String) return Optional_Boolean is
   begin
      if Kind (V) = JSON_Null_Type then
         return (Present => False);
      end if;
      return (Present => True, Value => Decode_Boolean (V, Where));
   end Decode_Optional_Boolean;

end Exponentialcms;
