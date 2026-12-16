# Changelog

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
- Added: CI validates the contract, checks that the generated client is current, builds the crate with the newest
  GNAT of Alire and runs the tests and the example against a mock of the API; the Contract workflow regenerates the
  client from the kernel's current contract and opens a pull request.
