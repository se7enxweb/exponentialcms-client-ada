--  The client against the mock of the API (tests/mock_server.py):
--
--     bin/test_client <fixtures directory> [mock url]
--
--  The decoding of the fixtures runs always; the client tests run when the mock URL is given.

with Ada.Command_Line;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNATCOLL.JSON;

with Exponentialcms;            use Exponentialcms;
with Exponentialcms.API;
with Exponentialcms.Models;
with Exponentialcms.Transport;

procedure Test_Client is

   package Models renames Exponentialcms.Models;

   Failures : Natural := 0;
   Checks   : Natural := 0;

   procedure Check (Condition : Boolean; What : String) is
   begin
      Checks := Checks + 1;
      if not Condition then
         Failures := Failures + 1;
         Ada.Text_IO.Put_Line ("FAIL " & What);
      end if;
   end Check;

   procedure Check_Equal (Actual, Expected : String; What : String) is
   begin
      Check (Actual = Expected, What & ": """ & Actual & """ is not """ & Expected & """");
   end Check_Equal;

   procedure Check_Equal (Actual, Expected : Long_Long_Integer; What : String) is
   begin
      Check (Actual = Expected,
             What & ": " & Integer_Image (Actual) & " is not " & Integer_Image (Expected));
   end Check_Equal;

   procedure Unexpected (What : String; E : Ada.Exceptions.Exception_Occurrence) is
   begin
      Check (False, What & ": " & Ada.Exceptions.Exception_Name (E) & " " & Ada.Exceptions.Exception_Message (E));
   end Unexpected;

   function Read_File (Path : String) return String is
      File   : Ada.Text_IO.File_Type;
      Result : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop
         Append (Result, Ada.Text_IO.Get_Line (File));
         Append (Result, ASCII.LF);
      end loop;
      Ada.Text_IO.Close (File);
      return To_String (Result);
   end Read_File;

   function Fixture (Directory, Name : String) return GNATCOLL.JSON.JSON_Value is
   begin
      return GNATCOLL.JSON.Read (Read_File (Ada.Directories.Compose (Directory, Name)), Name);
   end Fixture;

   ----------------------------------------------------------------------------------------------------------

   procedure Decodes_The_Fixtures (Directory : String) is
   begin
      declare
         Content : constant Models.Content :=
           Models.Decode_Content (Fixture (Directory, "content.json"));
         Version : constant Models.Version := Models.Decode_Version (Fixture (Directory, "version.json"));
         Page    : constant Models.Content_Page := Models.Decode_Content_Page (Fixture (Directory, "page.json"));
      begin
      Check_Equal (To_String (Content.Remote_Id), "9b47a1c2", "content remoteId");
      Check_Equal (Long_Long_Integer (Content.Languages.Length), 2, "content languages");
      Check (Version.Graphql.Schema_Hash.Present, "graphql schemaHash is there");
      Check_Equal (Value_Or (Version.Graphql.Schema_Hash), "5070c75d4671", "graphql schemaHash");
      Check_Equal (Page.Limit, 2, "page limit");
      Check (not Page.Links.Prev.Present, "links.prev is null");
      end;
   exception
      when E : others => Unexpected ("decodes the fixtures", E);
   end Decodes_The_Fixtures;

   procedure Decodes_Nested_Custom_Tags (Directory : String) is
      Content : constant Models.Content := Models.Decode_Content (Fixture (Directory, "content.json"));
      Intro   : Models.Rich_Text;
   begin
      Check (Models.Get_Field (Content, "intro", Intro), "the intro field");
      Check_Equal (Long_Long_Integer (Intro.Custom_Tags.Length), 1, "custom tags");
      declare
         Factbox : Models.Rich_Text_Custom_Tag := Intro.Custom_Tags.First_Element;
         Inside  : constant Models.Rich_Text_Custom_Tag_Vector := Models.To_Vector (Factbox.Children);
      begin
         Check_Equal (To_String (Factbox.Name), "factbox", "custom tag");
         Check_Equal (Value_Or (Factbox.Attributes.First_Element.Value), "Facts", "custom tag attribute");
         Check (not Factbox.Attributes.Last_Element.Value.Present, "a null attribute value");
         Check_Equal (Long_Long_Integer (Inside.Length), 1, "tags in the custom tag");
         Check_Equal (To_String (Inside.First_Element.Name), "quote", "the tag in the custom tag");
         Check_Equal (Value_Or (Inside.First_Element.Text), "Said", "the text of the tag in the custom tag");
         declare
            Deepest : constant Models.Rich_Text_Custom_Tag_Vector :=
              Models.To_Vector (Inside.First_Element.Children);
         begin
            Check_Equal (To_String (Deepest.First_Element.Name), "sub", "the tag two levels down");
            Check (Deepest.First_Element.Children.Is_Empty, "a tag without tags");
         end;
         --  A list of tags made from records is the list that was decoded.
         Check (Models.Rich_Text_Custom_Tag_Nodes."=" (Models.To_Nodes (Inside), Factbox.Children),
                "To_Nodes gives the same list");
         Factbox.Children := Models.To_Nodes (Models.Rich_Text_Custom_Tag_Vectors.Empty_Vector);
         Check (Factbox.Children.Is_Empty, "a tag whose tags were taken out");
         Check_Equal (Long_Long_Integer (Intro.Custom_Tags.First_Element.Children.Length), 1,
                      "the copy does not change the original");
      end;
   exception
      when E : others => Unexpected ("decodes nested custom tags", E);
   end Decodes_Nested_Custom_Tags;

   procedure Reads_The_Version (Base : String) is
      Client  : constant API.Client := API.Create (Base, Language => "ger-DE");
      Meta    : aliased Transport.Response_Meta;
   begin
      declare
         Version : constant Models.Version := Client.Get_Version (Meta => Meta'Access);
      begin
      Check_Equal (Version.Api, 1, "version api");
      Check_Equal (To_String (Version.Kernel), "6.0.15stable", "version kernel");
      Check (Version.Graphql.Enabled, "graphql enabled");
      Check_Equal (To_String (Meta.ETag), """v1""", "ETag");
      Check_Equal (To_String (Meta.Cache_Tags), "exp-schema, c57 l59", "cache tags");
      Check_Equal (To_String (Meta.Request_Id), "req-7", "request id");
      Check (Meta.Rate_Limit_Remaining.Present and then Meta.Rate_Limit_Remaining.Value = 99, "rate limit 99");
      Check (Transport.Schema_Matches (Meta), "the schema matches");
      end;
   exception
      when E : others => Unexpected ("reads the version", E);
   end Reads_The_Version;

   procedure Lists_Children (Base : String) is
      Client : constant API.Client :=
        API.Create (Base, Language => "ger-DE", Image_Aliases => "original,large", Bearer_Token => "expk_test");
      Diag   : aliased Transport.Diagnostics;
   begin
      declare
         Page : constant Models.Content_Page :=
           Client.List_Children
             (2,
              Limit       => Given (2),
              Sort        => Models.Given (Models.NAME),
              Order       => Models.Given (Models.DESC),
              Class       => "article,folder",
              Depth       => Given (2),
              Diagnostics => Diag'Access);
         First   : constant Models.Content := Page.Items.First_Element;
         Image   : Models.Image;
         Related : Models.Content_Reference_Vector;
         Intro   : Models.Rich_Text;
      begin
         Check_Equal (Long_Long_Integer (Page.Items.Length), 2, "items");
         Check_Equal (Page.Total, 42, "total");
         Check_Equal (Value_Or (Page.Next_Cursor), "ZXhwOjk=", "next cursor");
         Check_Equal (To_String (Page.Items.Element (2).Name), "Second", "second name");
         Check (not Page.Links.Prev.Present, "links.prev is null");

         Check (Models.Get_Field (First, "image", Image), "the image field");
         Check (Image.Width.Present and then Image.Width.Value = 800, "image width");
         Check_Equal (To_String (Image.Variations.First_Element.Alias), "large", "variation alias");
         Check (Image.Focal_Point.Present and then Image.Focal_Point.Value.X = 50, "focal point x");
         Check (Models.Get_Field (First, "related", Related), "the related field");
         Check (Related.First_Element.Main_Location_Id.Present
                and then Related.First_Element.Main_Location_Id.Value = 62, "related mainLocationId");
         Check (Models.Get_Field (First, "intro", Intro), "the intro field");
         Check_Equal (Value_Or (Intro.Text), "Hi", "intro text");
         Check (not Models.Get_Field (First, "empty", Image), "a null field is not there");
         Check (not Models.Get_Field (First, "missing", Image), "a missing field is not there");
      end;
   exception
      when E : others =>
         Unexpected ("lists children (" & To_String (Diag.Body_Text) & ")", E);
   end Lists_Children;

   procedure Language_And_Not_Modified (Base : String) is
      Client : constant API.Client := API.Create (Base, Language => "ger-DE");
      Meta   : aliased Transport.Response_Meta;
      Diag   : aliased Transport.Diagnostics;
   begin
      declare
         Content : constant Models.Content := Client.Get_Content (57, Lang => "eng-GB", Meta => Meta'Access);
      begin
         Check_Equal (To_String (Content.Name), "Hello", "content name");
         Check (Content.Location.Present and then Content.Location.Value.Id = 59, "location id");
      end;
      begin
         declare
            Content : constant Models.Content :=
              Client.Get_Content (57, If_None_Match => To_String (Meta.ETag), Diagnostics => Diag'Access);
            pragma Unreferenced (Content);
         begin
            Check (False, "a current ETag raises Not_Modified");
         end;
      exception
         when Not_Modified =>
            Check (Diag.Status = 304, "status 304");
            Check_Equal (To_String (Diag.Meta.ETag), """v1""", "ETag of the 304");
      end;
   exception
      when E : others => Unexpected ("language and not modified", E);
   end Language_And_Not_Modified;

   procedure Percent_Encodes_Paths (Base : String) is
      Client  : constant API.Client := API.Create (Base);
   begin
      declare
         Content : constant Models.Content := Client.Get_Content_By_Remote_Id ("a b/c");
      begin
         Check_Equal (Content.Id, 57, "content by remote id");
      end;
   exception
      when E : others => Unexpected ("percent-encodes paths", E);
   end Percent_Encodes_Paths;

   procedure Resolves_Searches_And_Reads_The_Document (Base : String) is
      Client : constant API.Client := API.Create (Base);
   begin
      declare
         --  the alias as urlAlias and as path (the mock wants both)
         Content : constant Models.Content := Client.Resolve ("/about/company");
      begin
         Check_Equal (To_String (Content.Class_Identifier), "article", "resolved class");
      end;
      declare
         Page : constant Models.Content_Page :=
           Client.Search ("hello world", Parent_Location_Id => Given (2), Cursor => "ZXhwOjk=");
      begin
         Check_Equal (Long_Long_Integer (Page.Items.Length), 2, "search items");
      end;
      declare
         Document : constant GNATCOLL.JSON.JSON_Value := Client.Get_Open_Api_Document;
         Version  : constant String := GNATCOLL.JSON.Get (Document, "openapi");
      begin
         Check_Equal (Version, "3.1.0", "openapi");
      end;
   exception
      when E : others => Unexpected ("resolves, searches and reads the document", E);
   end Resolves_Searches_And_Reads_The_Document;

   procedure Posts_With_And_Without_A_Body (Base : String) is
      Client : constant API.Client := API.Create (Base);
      Diag   : aliased Transport.Diagnostics;
   begin
      declare
         Draft : constant Models.Editorial_Version :=
           Client.Editorial_Drafts_Create
             (57, Payload => (From_Version => Given (3), Language => Given ("eng-GB")), If_Match => """c57-3""",
              Diagnostics => Diag'Access);
      begin
         Check_Equal (Draft.Version, 4, "the version of the new draft");
      end;
      declare
         Result : constant Models.Editorial_Schedule_Result := Client.Editorial_Drafts_Publish (57, 4);
      begin
         Check (Models."=" (Result.Status, Models.published), "published");
      end;
      declare
         Functions : Models.String_Vector;
      begin
         Functions.Append (To_Unbounded_String ("content/read"));
         Functions.Append (To_Unbounded_String ("content/edit"));
         declare
            Checks : constant Models.Access_Checks := Client.Access_Check (Functions, Diagnostics => Diag'Access);
            pragma Unreferenced (Checks);
         begin
            Check (False, "a forbidden access check raises Forbidden");
         end;
      exception
         when Forbidden =>
            Check (Diag.Status = 403, "status 403");
            Check (Diag.Problem.Present and then Models."=" (Diag.Problem.Value.Code, Models.forbidden),
                   "code forbidden");
      end;
   exception
      when E : others => Unexpected ("posts with and without a body (" & To_String (Diag.Body_Text) & ")", E);
   end Posts_With_And_Without_A_Body;

   procedure Error_Answers (Base : String) is
      Client : constant API.Client := API.Create (Base);
      Diag   : aliased Transport.Diagnostics;

      procedure Get (Id : Long_Long_Integer; Use_Diagnostics : Boolean := True) is
         Content : constant Models.Content :=
           (if Use_Diagnostics then Client.Get_Content (Id, Diagnostics => Diag'Access)
            else Client.Get_Content (Id));
         pragma Unreferenced (Content);
      begin
         Check (False, "content " & Integer_Image (Id) & " raises");
      end Get;
   begin
      begin
         Get (999);
      exception
         when E : Not_Found =>
            Check (Diag.Status = 404, "status 404");
            Check (Diag.Problem.Present, "problem details");
            if Diag.Problem.Present then
               Check (Models."=" (Diag.Problem.Value.Code, Models.not_found), "code not_found");
               Check_Equal (Value_Or (Diag.Problem.Value.Detail), "No content 999", "detail");
               Check_Equal (Value_Or (Diag.Problem.Value.Request_Id), "req-mock", "request id");
            end if;
            Check (Ada.Exceptions.Exception_Message (E)'Length > 0, "a message");
      end;
      begin
         Get (429);
      exception
         when Rate_Limited =>
            Check (Diag.Retry_After.Present and then Diag.Retry_After.Value = 30, "Retry-After 30");
      end;
      begin
         Get (400);
      exception
         when Bad_Request =>
            Check (Diag.Problem.Present and then Models."=" (Diag.Problem.Value.Code, Models.Unknown),
                   "an unknown code is Unknown");
      end;
      begin
         Get (502);
      exception
         when Server_Error =>
            Check (not Diag.Problem.Present, "no problem details");
            Check_Equal (To_String (Diag.Body_Text), "<h1>Bad gateway</h1>", "body of the 502");
      end;
      begin
         Get (500);
      exception
         when Invalid_Response =>
            Check (Length (Diag.Decode_Failure) > 0, "a decode failure");
      end;
      begin
         Get (999, Use_Diagnostics => False);
      exception
         when Not_Found =>
            Check (True, "without diagnostics");
      end;
   exception
      when E : others => Unexpected ("error answers", E);
   end Error_Answers;

   procedure Transport_Failure is
      Client : constant API.Client := API.Create ("http://127.0.0.1:1/api/content/v1");
      Diag   : aliased Transport.Diagnostics;
   begin
      declare
         Version : constant Models.Version := Client.Get_Version (Diagnostics => Diag'Access);
         pragma Unreferenced (Version);
      begin
         Check (False, "a host that does not answer raises Transport_Failed");
      end;
   exception
      when Transport_Failed =>
         Check (Length (Diag.Transport_Error) > 0, "a transport error");
      when E : others => Unexpected ("transport failure", E);
   end Transport_Failure;

   Fixtures : constant String :=
     (if Ada.Command_Line.Argument_Count >= 1 then Ada.Command_Line.Argument (1) else "../fixtures");
begin
   Decodes_The_Fixtures (Fixtures);
   Decodes_Nested_Custom_Tags (Fixtures);
   if Ada.Command_Line.Argument_Count >= 2 then
      declare
         Base : constant String := Ada.Command_Line.Argument (2) & "/api/content/v1";
      begin
         Reads_The_Version (Base);
         Lists_Children (Base);
         Language_And_Not_Modified (Base);
         Percent_Encodes_Paths (Base);
         Resolves_Searches_And_Reads_The_Document (Base);
         Posts_With_And_Without_A_Body (Base);
         Error_Answers (Base);
         Transport_Failure;
      end;
   else
      Ada.Text_IO.Put_Line ("SKIP the client tests: no mock URL");
   end if;
   Ada.Text_IO.Put_Line
     (Integer_Image (Long_Long_Integer (Checks)) & " checks, " & Integer_Image (Long_Long_Integer (Failures))
      & " failed");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Client;
