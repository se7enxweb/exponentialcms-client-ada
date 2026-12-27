# Changelog

## Unreleased

- Updated: The client is generated from the kernel's core contract at schema `2d23bd247fa3`: `RichText` carries its
  custom tags as data (`customTags`: name, attributes, text and the tags inside).
- Added: The generator knows a schema that holds a list of itself: `Models.Rich_Text_Custom_Tag.Children` is a
  `Rich_Text_Custom_Tag_Node_Vector`; `Models.To_Vector` gives its records and `Models.To_Nodes` makes one.

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json` (schema
  `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with
  the editorial, media and access feature sets. The scripts take `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and
  eztags fields carry `<field>_tags`.
- Added: Every operation of the contract is generated, not only GET: POST, PUT and DELETE through AWS.Client, with
  the request body as the formal `Payload`, a record of Models (`<Operation>_Body`) written as JSON with the
  components that are present. List parameters are vectors, sent comma separated; validation keywords, unions of
  several shapes and values of several types (as `JSON_Value`), path-level parameters and enumeration values that
  are not Ada names (`on-demand`, `limited`, `author`) are known to the generator.
- Added: `Client.Resolve` sends the alias as `urlAlias` and as the deprecated `path` (a kernel before the 6.0.15
  contract knows only `path`).
- Updated: `Get_Field` takes a `Content` (and still a `Content_Base`): `Content` is a record of its own now.
- Added: Tests: a POST with a JSON body, a POST without one, a comma separated list with a 403 problem, `/resolve`
  with `urlAlias` and `path`.

## 0.0.1

- Added: The Ada client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): a record for every schema with its decoder from GNATCOLL.JSON, optional values
  as `Optional_*` records and lists as vectors, and a function of `Exponentialcms.API.Client` for every operation.
- Added: Transport on the client of the Ada Web Server (HTTP, and HTTPS with OpenSSL): the client's language and
  image aliases, the bearer token (redirects are not followed with one), `If-None-Match` and 304, the headers of the
  answer in `Response_Meta`, an exception for every error answer and `Diagnostics` with the RFC 9457 problem details,
  `Retry-After`, the body and the headers.
- Added: `Models.Get_Field`, which reads a field of a content as a value type of the contract.
- Added: The Alire crate `exponentialcms_client`, with a test crate that pins it by path; the example `children`,
  which lists the content below a location page by page.
- Added: CI validates the contract, checks that the generated client is current, builds the crate with GNAT 14 of
  Alire and runs the tests and the example against a mock of the API; the Contract workflow regenerates the
  client from the kernel's current contract and opens a pull request.
