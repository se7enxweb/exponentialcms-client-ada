with Ada.Strings.Fixed;
with AWS.Client;
with AWS.Headers;
with AWS.Messages;
with AWS.Response;

package body Exponentialcms.Transport is

   Max_Redirects : constant := 5;

   procedure Configure
     (Self          : in out Connection;
      Base_URL      : String;
      Language      : String;
      Image_Aliases : String;
      Bearer_Token  : String;
      User_Agent    : String;
      Timeout       : Duration)
   is
   begin
      Self.Base_URL := To_Unbounded_String (Base_URL);
      Self.Language := To_Unbounded_String (Language);
      Self.Image_Aliases := To_Unbounded_String (Image_Aliases);
      Self.Bearer_Token := To_Unbounded_String (Bearer_Token);
      Self.User_Agent := To_Unbounded_String (User_Agent);
      Self.Timeout := Timeout;
   end Configure;

   function Percent_Encode (Text : String) return String is
      Hex    : constant String := "0123456789ABCDEF";
      Result : Unbounded_String;
   begin
      for C of Text loop
         if C in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '-' | '.' | '_' | '~' then
            Append (Result, C);
         else
            Append (Result, '%');
            Append (Result, Hex (Character'Pos (C) / 16 + 1));
            Append (Result, Hex (Character'Pos (C) mod 16 + 1));
         end if;
      end loop;
      return To_String (Result);
   end Percent_Encode;

   procedure Add_Segment (Item : in out Request; Segment : String) is
   begin
      Append (Item.Path, "/" & Percent_Encode (Segment));
   end Add_Segment;

   procedure Add_Query (Item : in out Request; Name, Value : String) is
   begin
      if Length (Item.Query) > 0 then
         Append (Item.Query, "&");
      end if;
      Append (Item.Query, Percent_Encode (Name) & "=" & Percent_Encode (Value));
      if Name = "lang" then
         Item.Has_Language := True;
      elsif Name = "imageAliases" then
         Item.Has_Image_Aliases := True;
      end if;
   end Add_Query;

   --  An absolute URL as its scheme and authority (http://host:port) and its path (with the query).
   procedure Split (URL : String; Host : out Unbounded_String; Path : out Unbounded_String) is
      Scheme : constant Natural := Ada.Strings.Fixed.Index (URL, "://");
      Slash  : Natural;
   begin
      if Scheme = 0 then
         raise Transport_Failed with "not an absolute http or https URL: " & URL;
      end if;
      Slash := Ada.Strings.Fixed.Index (URL (Scheme + 3 .. URL'Last), "/");
      if Slash = 0 then
         Host := To_Unbounded_String (URL);
         Path := Null_Unbounded_String;
      else
         Host := To_Unbounded_String (URL (URL'First .. Slash - 1));
         Path := To_Unbounded_String (URL (Slash .. URL'Last));
      end if;
   end Split;

   function Trim_Slashes (Text : String) return String is
      Last : Natural := Text'Last;
   begin
      while Last >= Text'First and then Text (Last) = '/' loop
         Last := Last - 1;
      end loop;
      return Text (Text'First .. Last);
   end Trim_Slashes;

   function Header_Integer (Data : AWS.Response.Data; Name : String) return Optional_Integer is
      Text : constant String := Ada.Strings.Fixed.Trim (AWS.Response.Header (Data, Name), Ada.Strings.Both);
   begin
      if Text'Length = 0 then
         return (Present => False);
      end if;
      return (Present => True, Value => Long_Long_Integer'Value (Text));
   exception
      when Constraint_Error =>
         return (Present => False);
   end Header_Integer;

   procedure Fail_Transport (Diag : access Diagnostics; Message : String) with No_Return is
   begin
      if Diag /= null then
         Diag.Transport_Error := To_Unbounded_String (Message);
      end if;
      raise Transport_Failed with Message;
   end Fail_Transport;

   function Execute
     (Self  : Connection'Class;
      Item  : Request;
      Meta  : access Response_Meta;
      Diag  : access Diagnostics) return JSON_Value
   is
      Token     : constant String := To_String (Self.Bearer_Token);
      Method    : constant String := (if Length (Item.Method) = 0 then "GET" else To_String (Item.Method));
      Query     : Unbounded_String := Item.Query;
      Headers   : AWS.Headers.List;
      Host      : Unbounded_String;
      Path      : Unbounded_String;
      Data      : AWS.Response.Data;
      Info      : Response_Meta;
      Status    : Natural := 0;
      Body_Text : Unbounded_String;
   begin
      if Diag /= null then
         Diag.all := (others => <>);
      end if;

      --  The client's language and image aliases, unless the request sets its own
      if Item.Accepts_Language and then not Item.Has_Language and then Length (Self.Language) > 0 then
         Append (Query, (if Length (Query) > 0 then "&" else "") & "lang="
                 & Percent_Encode (To_String (Self.Language)));
      end if;
      if Item.Accepts_Image_Aliases and then not Item.Has_Image_Aliases and then Length (Self.Image_Aliases) > 0
      then
         Append (Query, (if Length (Query) > 0 then "&" else "") & "imageAliases="
                 & Percent_Encode (To_String (Self.Image_Aliases)));
      end if;

      Headers.Add ("Accept", "application/json");
      if Token /= "" then
         Headers.Add ("Authorization", "Bearer " & Token);
      end if;
      if Length (Item.If_None_Match) > 0 then
         Headers.Add ("If-None-Match", To_String (Item.If_None_Match));
      end if;
      if Length (Item.If_Match) > 0 then
         Headers.Add ("If-Match", To_String (Item.If_Match));
      end if;
      if Item.Has_Payload and then Method /= "POST" then
         --  Post takes the content type as an argument; Put and Delete as a header
         Headers.Add ("Content-Type", "application/json");
      end if;

      Split (Trim_Slashes (To_String (Self.Base_URL)), Host, Path);
      Append (Path, Item.Path);
      if Length (Query) > 0 then
         Append (Path, "?" & Query);
      end if;

      for Hop in 0 .. Max_Redirects loop
         begin
            declare
               Link : AWS.Client.HTTP_Connection;
            begin
               AWS.Client.Create
                 (Link,
                  Host       => To_String (Host),
                  Persistent => False,
                  Timeouts   => AWS.Client.Timeouts (Each => Self.Timeout),
                  User_Agent => To_String (Self.User_Agent));
               if Method = "GET" then
                  AWS.Client.Get (Link, Data, URI => To_String (Path), Headers => Headers);
               elsif Method = "POST" then
                  AWS.Client.Post
                    (Link, Result => Data, Data => To_String (Item.Payload),
                     Content_Type => (if Item.Has_Payload then "application/json" else ""),
                     URI => To_String (Path), Headers => Headers);
               elsif Method = "PUT" then
                  AWS.Client.Put (Link, Result => Data, Data => To_String (Item.Payload), URI => To_String (Path),
                                  Headers => Headers);
               elsif Method = "DELETE" then
                  AWS.Client.Delete (Link, Result => Data, Data => To_String (Item.Payload),
                                     URI => To_String (Path), Headers => Headers);
               else
                  raise Transport_Failed with Method & " is not a method AWS.Client sends";
               end if;
               AWS.Client.Close (Link);
            end;
         exception
            when E : others =>
               Fail_Transport (Diag, Ada.Exceptions.Exception_Message (E));
         end;

         Status := Natural'Value (AWS.Messages.Image (AWS.Response.Status_Code (Data)));
         Body_Text := AWS.Response.Message_Body (Data);

         --  AWS reports a connection it could not make or a timeout as an answer it builds itself: 400 or 408
         --  with the body "GET request error. ..." or "GET Timeout", and without the Date header every server
         --  sends.
         if Status in 400 | 408 and then AWS.Response.Header (Data, "Date") = ""
           and then Ada.Strings.Fixed.Index (To_String (Body_Text), "GET ") = 1
         then
            Fail_Transport (Diag, To_String (Body_Text));
         end if;

         --  Without a bearer token a redirect is followed; with one it is not, so the token never goes to
         --  another host (the redirect is Unexpected_Status).
         exit when Token /= "" or else Status not in 301 | 302 | 303 | 307 | 308
           or else AWS.Response.Header (Data, "Location") = "" or else Hop = Max_Redirects;
         declare
            Location : constant String := AWS.Response.Header (Data, "Location");
         begin
            if Ada.Strings.Fixed.Index (Location, "://") > 0 then
               Split (Location, Host, Path);
            elsif Location (Location'First) = '/' then
               Path := To_Unbounded_String (Location);
            else
               exit;
            end if;
         end;
      end loop;

      Info.Status := Status;
      Info.ETag := To_Unbounded_String (AWS.Response.Header (Data, "ETag"));
      Info.Schema := To_Unbounded_String (AWS.Response.Header (Data, "X-Exponential-Schema"));
      Info.Cache_Tags := To_Unbounded_String (AWS.Response.Header (Data, "X-Exponential-Cache-Tags"));
      Info.Request_Id := To_Unbounded_String (AWS.Response.Header (Data, "X-Request-Id"));
      Info.Rate_Limit_Remaining := Header_Integer (Data, "X-RateLimit-Remaining");
      Info.Retry_After := Header_Integer (Data, "Retry-After");
      if Meta /= null then
         Meta.all := Info;
      end if;
      if Diag /= null then
         Diag.Status := Status;
         Diag.Meta := Info;
         Diag.Retry_After := Info.Retry_After;
         Diag.Body_Text := Body_Text;
      end if;

      if Status in 200 .. 299 then
         declare
            Parsed : constant Read_Result := Read (To_String (Body_Text));
         begin
            if not Parsed.Success then
               if Diag /= null then
                  Diag.Decode_Failure := To_Unbounded_String (Format_Parsing_Error (Parsed.Error));
               end if;
               raise Invalid_Response with
                 To_String (Item.Operation) & ": the answer is not JSON: " & Format_Parsing_Error (Parsed.Error);
            end if;
            return Parsed.Value;
         end;
      end if;

      if Status = 304 then
         raise Not_Modified with "304 not modified";
      end if;

      --  An error answer, with problem details when it has them
      declare
         Problem : Models.Optional_Problem;
         Id      : Ada.Exceptions.Exception_Id;
      begin
         if Length (Body_Text) > 0 then
            declare
               Parsed : constant Read_Result := Read (To_String (Body_Text));
            begin
               if Parsed.Success and then Kind (Parsed.Value) = JSON_Object_Type then
                  Problem := (Present => True, Value => Models.Decode_Problem (Parsed.Value));
               end if;
            exception
               when Decode_Error =>
                  Problem := (Present => False);
            end;
         end if;
         if Diag /= null then
            Diag.Problem := Problem;
         end if;

         case Status is
            when 400 => Id := Bad_Request'Identity;
            when 401 => Id := Unauthorized'Identity;
            when 403 => Id := Forbidden'Identity;
            when 404 => Id := Not_Found'Identity;
            when 406 => Id := Not_Acceptable'Identity;
            when 429 => Id := Rate_Limited'Identity;
            when 500 .. 599 => Id := Server_Error'Identity;
            when others => Id := Unexpected_Status'Identity;
         end case;
         if Problem.Present and then Models."=" (Problem.Value.Code, Models.disabled) then
            Id := Disabled'Identity;
         end if;

         if Problem.Present then
            Ada.Exceptions.Raise_Exception
              (Id,
               Integer_Image (Long_Long_Integer (Status)) & " " & Models.To_String (Problem.Value.Code) & ": "
               & To_String (Problem.Value.Title)
               & (if Problem.Value.Detail.Present then " (" & To_String (Problem.Value.Detail.Value) & ")" else ""));
         else
            Ada.Exceptions.Raise_Exception
              (Id, Integer_Image (Long_Long_Integer (Status)) & " " & To_String (Item.Operation));
         end if;
      end;
   end Execute;

   procedure Decode_Failed (Diag : access Diagnostics; Error : Ada.Exceptions.Exception_Occurrence) is
      Message : constant String := Ada.Exceptions.Exception_Message (Error);
   begin
      if Diag /= null then
         Diag.Decode_Failure := To_Unbounded_String (Message);
      end if;
      raise Invalid_Response with Message;
   end Decode_Failed;

end Exponentialcms.Transport;
