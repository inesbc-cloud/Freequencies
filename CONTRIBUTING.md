# Contributing · Contribuir

Freequencies is made by and for the club scene. Bug reports, translations, design ideas and code are
all welcome. *A Freequencies é feita pela e para a cena. Bugs, traduções, ideias de design e código
são todos bem-vindos — podes escrever em português.*

## Before you start

- Read [ADR 0001 (architecture)](docs/adr/0001-architecture.md) and the [roadmap](docs/ROADMAP.md).
  Big decisions are written down as [ADRs](docs/adr/0000-index.md); a change that alters one comes
  with a new ADR.
- Freequencies composes existing modules. **Calendar features belong in
  [Scala](https://github.com/vpavlin/scala)**, sync and transport in
  [Loam](https://github.com/vpavlin/loam-transport); open them there so every app benefits.
- Keep it **local-first**: no server, no analytics, no third-party calls without a switch in the
  PRIVACY panel and a line in [SECURITY.md](SECURITY.md).
- Desktop (Basecamp) and Android stay at parity: if a feature lands on one, open an issue for the other.

## Making a change

1. Open an issue first for anything bigger than a fix, so we can agree on the shape.
2. Branch from `main`, keep the pull request to one thing.
3. Run the tests: `node --experimental-strip-types freequencies-ui/test/run.mjs`
   (preview: see [freequencies-ui/README.md](freequencies-ui/README.md)).
4. New UI text goes through `i18n.js` with both English and Portuguese.
5. Never commit secrets, real contact details, private hostnames or personal data in fixtures.
   Use `example.org` addresses.

## Security problems

Don't open a public issue: see [SECURITY.md](SECURITY.md).

## Licence

By contributing you agree that your work is released under the same terms as the project:
[MIT](LICENSE-MIT) or [Apache 2.0](LICENSE-APACHE), at the user's option.

## Be kind

This is a community space. Treat people the way you'd want to be treated at the door of a good
night: respect, no harassment, no discrimination. Maintainers may remove anything that isn't.
