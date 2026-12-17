# exponentialcms-client (Ada)

The Ada client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

An [Alire](https://alire.ada.dev/) crate for Ada 2012 and later: the requests go through the client of the
[Ada Web Server](https://github.com/AdaCore/aws) (HTTP, and HTTPS with OpenSSL), the answers are read with
GNATCOLL.JSON into plain records, and an error answer raises an exception whose RFC 9457 problem details stay in a
`Diagnostics` record.

Nothing in `src/exponentialcms-models.*` and `src/exponentialcms-api.*` is written by hand: `scripts/generate.sh`
generates them from the contract, and CI fails when the committed code differs from what the contract generates. The
Contract workflow takes the kernel's current contract every day, validates it as OpenAPI 3.1, regenerates the client
and opens a pull request.

## Install

GNAT 12 to 14 through Alire (CI builds with `gnat_native` 14 on Linux; AWS 25 of the Alire index does not build
with GNAT 15 yet). AWS needs
OpenSSL's development files (`libssl-dev`, `openssl-devel`) and `make`.

Until the crate is in the Alire index, take it from this repository by its tag:

```sh
alr with exponentialcms_client --use=https://github.com/se7enxweb/exponentialcms-client-ada --commit=<commit of v0.0.1>
```

Once it is in the index:

```sh
alr with exponentialcms_client
```

Then `with "exponentialcms_client";` in your project file. Without Alire, add `exponentialcms_client.gpr` to
`GPR_PROJECT_PATH` next to AWS and GNATCOLL.

## Use

```ada
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;     use Ada.Strings.Unbounded;
with Ada.Text_IO;               use Ada.Text_IO;
with Exponentialcms;            use Exponentialcms;
with Exponentialcms.API;
with Exponentialcms.Models;
with Exponentialcms.Transport;

procedure Show is
   Client : constant API.Client :=
     API.Create ("https://www.example.com/api/content/v1",
                 Language     => "eng-GB",
                 Bearer_Token => Ada.Environment_Variables.Value ("EXPONENTIAL_API_KEY", ""));
   Diag   : aliased Transport.Diagnostics;
begin
   declare
      Page  : constant Models.Content_Page :=
        Client.List_Children (2, Limit => Given (10), Sort => Models.Given (Models.PUBLISHED));
      Image : Models.Image;
   begin
      for Item of Page.Items loop
         Put_Line (Integer_Image (Item.Id) & " " & To_String (Item.Name) & " (" & To_String (Item.Class_Identifier) & ")");
         if Models.Get_Field (Item, "image", Image) then
            Put_Line ("  image " & Value_Or (Image.Url));
         end if;
      end loop;
   end;

   declare
      Content : constant Models.Content := Client.Get_Content (57, Diagnostics => Diag'Access);
   begin
      Put_Line (To_String (Content.Name));
   end;
exception
   when Not_Found =>
      Put_Line ("not there, or not readable");
end Show;
```

- Every operation of the contract is a function of `Exponentialcms.API.Client` (`Get_Content`, `List_Children`,
  `Search`, `Resolve_Path`, `Get_Version` ...): the required parameters come first, the optional ones have
  defaults: `""` for a string (`Lang`, `Image_Aliases`, `Cursor`, `If_None_Match` ...), and `Given (...)` for
  a number or a choice (`Limit => Given (10)`, `Order => Models.Given (Models.DESC)`).
- A function gives the record of the contract (`Exponentialcms.Models`). Component names are the contract's names in
  Ada case (`remoteId` is `Remote_Id`; a name that is a reserved word gets `_Value`: the schema `Range` is
  `Range_Value`). A value the contract lets be null or absent is an `Optional_*` record (`Present`, `Value`;
  `Value_Or` for strings); a list is a vector, empty when the answer has none.
- `Meta => M'Access` (an aliased `Transport.Response_Meta`) receives the headers of the answer: `ETag`,
  `X-Exponential-Schema`, `X-Exponential-Cache-Tags`, `X-Request-Id`, `X-RateLimit-Remaining`, `Retry-After`.
- `API.Create` takes the base URL, the language and image aliases every request reads unless it sets its own, the
  bearer token (a personal API key `expk_...` or an OAuth2 access token; without one the requests run as the
  anonymous user), the user agent and the timeout.
- An error answer raises an exception of `Exponentialcms`: `Not_Found`, `Unauthorized`, `Forbidden`,
  `Bad_Request`, `Rate_Limited`, `Disabled`, `Server_Error`, `Not_Modified` (304 to `If_None_Match`),
  `Unexpected_Status`, `Invalid_Response` (an answer that is not the contract's JSON) and `Transport_Failed` (no
  answer). Its message says the status and the problem; pass `Diagnostics => D'Access` to keep the status, the
  problem details (`Code`, `Title`, `Detail`, `Request_Id`), `Retry_After`, the body and the headers. Problem
  codes this client does not know yet are `Models.Unknown`.
- Without a bearer token a redirect is followed (up to five); with one it is not, so the token never goes to another
  host (a 3xx is `Unexpected_Status`).
- The fields of a content stay the JSON object of the answer (`Item.Fields`, a `GNATCOLL.JSON.JSON_Value`);
  `Models.Get_Field (Item, Name, Value)` reads one as a value type of the contract (`Models.Image`,
  `Models.Rich_Text`, `Models.Price`, `Models.Content_Reference_Vector` ...) and is False when the content has
  no such field or it is null.
- A `Client` holds settings only and opens a connection per request, so tasks can share one.
- HTTPS goes through AWS's OpenSSL layer with AWS's default TLS configuration; set certificate checks and trusted
  CAs with `AWS.Net.SSL.Initialize_Default_Config` before the first request.

The example lists the content below a location, page by page (built with the tests):

```sh
cd tests && alr build && bin/children https://www.example.com/api/content/v1 2 eng-GB
```

Every answer carries the server's schema hash (`X-Exponential-Schema`); `Transport.Schema_Matches (Meta)` compares
it with `Exponentialcms.Models.Schema_Hash`, the hash this client was generated from, to know when the client
should be regenerated.

## Tests

`tests/` is a crate that pins this one by path. Its `test_client` decodes the fixtures and, given the URL of the
mock of the API, runs the client tests against it:

```sh
python3 tests/mock_server.py mock-port.txt &
cd tests && alr build && bin/test_client fixtures http://127.0.0.1:$(cat ../mock-port.txt)
```

CI builds the crate and the tests with GNAT 14 of Alire on Linux, runs the tests and the example against the
mock, and builds the consumer program.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Content` with its fields as JSON values. For typed records of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- Zig: [exponentialcms-client-zig](https://github.com/se7enxweb/exponentialcms-client-zig), on std.http.Client
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)
## Versions

The first version is 0.0.1 (`version` in `alire.toml`). A version is a tag `v<version>` on `main` with a GitHub
release; a published version is never changed or replaced.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md). AWS and GNATCOLL,
which the client links with, are GPL-3.0 with the GCC Runtime Library Exception.
