--  The requests of the client: the URL, the headers, the answer's meta data and the diagnostics of an error.
--  The operations of Exponentialcms.API are built on Execute; an application uses Connection only through
--  API.Client, and Response_Meta and Diagnostics to read what an answer said.

with Ada.Exceptions;
with Exponentialcms.Models;

package Exponentialcms.Transport is

   type Connection is tagged record
      Base_URL      : Unbounded_String;
      Language      : Unbounded_String;
      Image_Aliases : Unbounded_String;
      Bearer_Token  : Unbounded_String;
      User_Agent    : Unbounded_String;
      Timeout       : Duration := 30.0;
   end record;
   --  The settings of a client. A connection to the server is opened per request and closed after it.

   procedure Configure
     (Self          : in out Connection;
      Base_URL      : String;
      Language      : String;
      Image_Aliases : String;
      Bearer_Token  : String;
      User_Agent    : String;
      Timeout       : Duration);

   --  The headers of an answer. A string the answer did not have is empty.
   type Response_Meta is record
      Status               : Natural := 0;
      ETag                 : Unbounded_String;  --  ETag, for If_None_Match
      Schema               : Unbounded_String;  --  X-Exponential-Schema: the server's schema hash
      Cache_Tags           : Unbounded_String;  --  X-Exponential-Cache-Tags
      Request_Id           : Unbounded_String;  --  X-Request-Id
      Rate_Limit_Remaining : Optional_Integer;  --  X-RateLimit-Remaining
      Retry_After          : Optional_Integer;  --  Retry-After, in seconds
   end record;

   function Schema_Matches (Meta : Response_Meta) return Boolean is
     (To_String (Meta.Schema) = Models.Schema_Hash);
   --  True when the server's schema is the one this client was generated from.

   --  What went wrong in an operation that raised an exception: the status and headers of the answer, its
   --  problem details (RFC 9457) when it had them, its body, or the failure below HTTP.
   type Diagnostics is record
      Status          : Natural := 0;
      Problem         : Models.Optional_Problem;
      Retry_After     : Optional_Integer;
      Body_Text       : Unbounded_String;
      Meta            : Response_Meta;
      Transport_Error : Unbounded_String;  --  set with Transport_Failed
      Decode_Failure  : Unbounded_String;  --  set with Invalid_Response
   end record;

   --  A request being built by an operation.
   type Request is record
      Operation             : Unbounded_String;
      Path                  : Unbounded_String;  --  percent-encoded, each segment with its leading /
      Query                 : Unbounded_String;  --  percent-encoded name=value pairs joined by &
      Has_Language          : Boolean := False;
      Has_Image_Aliases     : Boolean := False;
      If_None_Match         : Unbounded_String;
      If_Match              : Unbounded_String;  --  the ETag a write is about: 412 when it changed since
      Method                : Unbounded_String;  --  GET (also when empty), POST, PUT, PATCH or DELETE
      Payload               : Unbounded_String;  --  the request body, JSON, when Has_Payload
      Has_Payload           : Boolean := False;
      Accepts_Language      : Boolean := False;
      Accepts_Image_Aliases : Boolean := False;
   end record;

   procedure Add_Segment (Item : in out Request; Segment : String);
   procedure Add_Query (Item : in out Request; Name, Value : String);

   function Percent_Encode (Text : String) return String;
   --  Every byte but the unreserved characters of RFC 3986 as %XX.

   function Execute
     (Self  : Connection'Class;
      Item  : Request;
      Meta  : access Response_Meta;
      Diag  : access Diagnostics) return JSON_Value;
   --  Sends the request and gives the JSON of a 2xx answer; raises the exception of an error answer.

   procedure Decode_Failed (Diag : access Diagnostics; Error : Ada.Exceptions.Exception_Occurrence)
     with No_Return;
   --  Raises Invalid_Response for a 2xx answer that is not the type of the contract.

end Exponentialcms.Transport;
