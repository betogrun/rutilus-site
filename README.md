# rutilus.dev

Official website for **[Rutilus](https://github.com/betogrun/rutilus)** — built and served live with Rutilus itself on **Cloudflare Workers** via `ruby.wasm`.

## Endpoints

- `GET /` — Landing page rendered dynamically with Rutilus safe-by-default ERB.
- `GET /status` — Live JSON endpoint exposing `Rutilus::VERSION`, `RUBY_VERSION`, and runtime metadata from the edge.

## Development

```bash
bundle install
npm install

bundle exec rutilus test       # native CRuby unit tests
bundle exec rutilus typecheck  # TypeScript check on generated .rutilus/ runtime
bundle exec rutilus dev        # local Cloudflare workerd server
bundle exec rutilus deploy     # deploy live to https://rutilus.dev
```

## License

MIT
