# Owner checklist: the Alire index for exponentialcms_client

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
source archive. The Alire community index is a separate step: a pull request to
[alire-project/alire-index](https://github.com/alire-project/alire-index) that adds the manifest of one version. It is
reviewed by the index maintainers and their CI builds the crate. The crate name `exponentialcms_client` was free in
the index on 2026-12-16.

**State (2026-12-17): waiting for the owner.** 0.0.1 and 0.0.2 are GitHub releases; the crate is not in the index yet. Until it
is, a project takes it from the repository: `alr with exponentialcms_client --use=<repository URL> --commit=<commit>`.

## 1. Once: the GitHub account

`alr publish` opens the pull request from a fork of alire-index under a personal GitHub account (an organization
cannot fork it for this), and the manifest names that account as a maintainer.

1. Sign in to GitHub with the account that is to maintain the crate in the index.
2. Add the line `maintainers-logins = ["<login>"]` to `alire.toml` in this repository (more logins may follow), commit
   it to `main` and release it as the next version (the index takes the manifest of a tag, and 0.0.1 has none of
   this line: `alr publish` adds it to the submitted manifest when asked, so 0.0.1 can be submitted without a new
   version, see step 2).
3. A GitHub token for `alr` (Settings, Developer settings, Personal access tokens, classic, scope `public_repo`):

   ```sh
   export GH_USERNAME=<login>
   export GH_TOKEN=<token>
   ```

## 2. Each version: alr publish

On a machine with `alr` 2.x (not one of the servers; any workstation, or a GitHub Codespace):

```sh
git clone https://github.com/se7enxweb/exponentialcms-client-ada
cd exponentialcms-client-ada
git checkout v0.0.1
alr publish --skip-build      # the tag's commit is on GitHub; CI built and tested it
```

`alr publish` checks the manifest, asks for the missing `maintainers-logins` (give `<login>`), forks alire-index to
`<login>/alire-index`, commits `index/ex/exponentialcms_client/exponentialcms_client-0.0.1.toml` with the origin
`git+https://github.com/se7enxweb/exponentialcms-client-ada.git` and the tag's commit, and opens the pull request.
Without `GH_TOKEN` it writes the manifest to `alire/releases/` and prints the steps to open the pull request by hand.

## 3. The review

The index CI builds the crate (with AWS and GNATCOLL) on Linux, macOS and Windows. Answer the maintainers' questions
on the pull request; it is merged by them. Then `alr search exponentialcms_client` finds the crate and
<https://alire.ada.dev/crates/exponentialcms_client> shows it; the install line of the README changes to
`alr with exponentialcms_client` in the next version.

## Afterwards

- Each later tag: step 2 with that tag. The index never changes a version that is in it, like the tags here.
- More maintainers: add their logins to `maintainers-logins` in `alire.toml`; the next submitted version carries them.
