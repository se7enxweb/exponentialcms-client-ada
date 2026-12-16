--  The smallest program on the client: it builds against the crate and prints the versions.

with Ada.Text_IO;
with Exponentialcms;
with Exponentialcms.API;
with Exponentialcms.Models;

procedure Consumer is
   Client : constant Exponentialcms.API.Client :=
     Exponentialcms.API.Create ("https://www.example.com/api/content/v1");
   pragma Unreferenced (Client);
begin
   Ada.Text_IO.Put_Line
     ("exponentialcms " & Exponentialcms.Library_Version & ", schema " & Exponentialcms.Models.Schema_Hash);
end Consumer;
