--  Lists the content below a location, page by page.
--
--     children https://www.example.com/api/content/v1 [location id, default 2] [language]
--
--  A key in EXPONENTIAL_API_KEY is sent as the bearer token; without one the requests run as the anonymous user.

with Ada.Command_Line;          use Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;     use Ada.Strings.Unbounded;
with Ada.Text_IO;               use Ada.Text_IO;

with Exponentialcms;            use Exponentialcms;
with Exponentialcms.API;
with Exponentialcms.Models;
with Exponentialcms.Transport;

procedure Children is
begin
   if Argument_Count < 1 then
      Put_Line (Standard_Error, "usage: children <base url> [location id] [language]");
      Set_Exit_Status (2);
      return;
   end if;

   declare
      Location : constant Long_Long_Integer :=
        (if Argument_Count >= 2 then Long_Long_Integer'Value (Argument (2)) else 2);
      Client   : constant API.Client :=
        API.Create
          (Argument (1),
           Language     => (if Argument_Count >= 3 then Argument (3) else ""),
           Bearer_Token => Ada.Environment_Variables.Value ("EXPONENTIAL_API_KEY", ""));
      Diag     : aliased Transport.Diagnostics;
      Cursor   : Unbounded_String;
   begin
      loop
         declare
            Page : constant Models.Content_Page :=
              Client.List_Children
                (Location, Limit => Given (50), Cursor => To_String (Cursor), Diagnostics => Diag'Access);
         begin
            for Item of Page.Items loop
               Put_Line (Integer_Image (Item.Id) & ASCII.HT & To_String (Item.Class_Identifier) & ASCII.HT
                         & To_String (Item.Name));
            end loop;
            exit when not Page.Next_Cursor.Present;
            Cursor := Page.Next_Cursor.Value;
         end;
      end loop;
   exception
      when Not_Found | Unauthorized | Forbidden | Bad_Request | Rate_Limited | Disabled | Server_Error =>
         if Diag.Problem.Present then
            Put_Line (Standard_Error, Integer_Image (Long_Long_Integer (Diag.Status)) & " "
                      & To_String (Diag.Problem.Value.Title) & " (" & Value_Or (Diag.Problem.Value.Detail) & ")");
         else
            Put_Line (Standard_Error, "status " & Integer_Image (Long_Long_Integer (Diag.Status)));
         end if;
         Set_Exit_Status (Failure);
   end;
end Children;
