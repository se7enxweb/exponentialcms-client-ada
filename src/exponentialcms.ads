--  The Ada client of the Exponential content REST API (/api/content/v1).
--
--  Exponentialcms.API     the Client, with one function per operation of the contract (generated)
--  Exponentialcms.Models  the value types of the contract and their decoders (generated)
--  Exponentialcms.Transport  the requests, the headers of an answer and the diagnostics of an error
--
--  This package holds the version, the exceptions of an error answer and the optional scalars.

with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNATCOLL.JSON;         use GNATCOLL.JSON;

package Exponentialcms is

   Library_Version : constant String := "0.0.2";
   --  The version of this client.

   Default_User_Agent : constant String := "exponentialcms-client-ada/" & Library_Version;

   --  An error answer raises one of these, with "<status> <code>: <title> (<detail>)" as its message; pass
   --  Diagnostics to an operation to keep the status, the problem details, Retry-After and the headers.

   Not_Modified      : exception;  --  304 to If_None_Match: the ETag is current
   Bad_Request       : exception;  --  400
   Unauthorized      : exception;  --  401: the key or token is not valid
   Forbidden         : exception;  --  403
   Not_Found         : exception;  --  404: not there, or not readable by this user
   Not_Acceptable    : exception;  --  406
   Rate_Limited      : exception;  --  429: see Diagnostics.Retry_After
   Disabled          : exception;  --  the problem code disabled: the API is switched off
   Server_Error      : exception;  --  5xx
   Unexpected_Status : exception;  --  any other status (a redirect with a bearer token is one)
   Invalid_Response  : exception;  --  a 2xx answer that is not the JSON the contract describes
   Transport_Failed  : exception;  --  no answer: the connection, TLS or a timeout failed

   Decode_Error : exception;
   --  A JSON value is not the type of the contract (Models.Get_Field raises it; an operation raises
   --  Invalid_Response instead).

   --  A value the contract lets be null or absent.

   type Optional_String (Present : Boolean := False) is record
      case Present is
         when True  => Value : Unbounded_String;
         when False => null;
      end case;
   end record;

   type Optional_Integer (Present : Boolean := False) is record
      case Present is
         when True  => Value : Long_Long_Integer;
         when False => null;
      end case;
   end record;

   type Optional_Float (Present : Boolean := False) is record
      case Present is
         when True  => Value : Long_Float;
         when False => null;
      end case;
   end record;

   type Optional_Boolean (Present : Boolean := False) is record
      case Present is
         when True  => Value : Boolean;
         when False => null;
      end case;
   end record;

   function Given (Value : String) return Optional_String is
     ((Present => True, Value => To_Unbounded_String (Value)));
   function Given (Value : Long_Long_Integer) return Optional_Integer is ((Present => True, Value => Value));
   function Given (Value : Long_Float) return Optional_Float is ((Present => True, Value => Value));
   function Given (Value : Boolean) return Optional_Boolean is ((Present => True, Value => Value));

   function Value_Or (Item : Optional_String; Default : String := "") return String is
     (if Item.Present then To_String (Item.Value) else Default);

   function Integer_Image (Value : Long_Long_Integer) return String;
   --  The decimal digits, without the leading space of 'Image.

   --  The decoders the generated models are built on. Where names the value in an error message.

   function Member (V : JSON_Value; Name : String) return JSON_Value;
   --  The member Name of an object, null when it is not there.

   procedure Expect_Object (V : JSON_Value; Where : String);
   procedure Expect_Array (V : JSON_Value; Where : String);

   function Decode_String (V : JSON_Value; Where : String) return Unbounded_String;
   function Decode_Integer (V : JSON_Value; Where : String) return Long_Long_Integer;
   function Decode_Float (V : JSON_Value; Where : String) return Long_Float;
   function Decode_Boolean (V : JSON_Value; Where : String) return Boolean;
   function Decode_JSON (V : JSON_Value; Where : String) return JSON_Value;

   function Decode_Optional_String (V : JSON_Value; Where : String) return Optional_String;
   function Decode_Optional_Integer (V : JSON_Value; Where : String) return Optional_Integer;
   function Decode_Optional_Float (V : JSON_Value; Where : String) return Optional_Float;
   function Decode_Optional_Boolean (V : JSON_Value; Where : String) return Optional_Boolean;

end Exponentialcms;
