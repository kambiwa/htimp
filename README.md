# Htimp

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

## Development seed accounts

For local development only, set `HTIMP_SEED_USER_PASSWORD` to a password that is at least 12 characters and no more than 72 bytes, then run:

```sh
export HTIMP_SEED_USER_PASSWORD='your-local-development-password'
mix run priv/repo/seeds.exs
```

The same environment-provided password is assigned to these demo accounts:

* `superadmin@htimp.example.test`
* `admin@htimp.example.test`
* `registry@htimp.example.test`
* `lecturer@htimp.example.test`
* `student@htimp.example.test`
* `admissions@htimp.example.test`
* `finance@htimp.example.test`
* `clinical@htimp.example.test`

The seed creates their roles and linked student/staff profiles. Do not run these development seeds in production.

Ready to run in production? Please [check our deployment guides](https://phoenix.hexdocs.pm/deployment.html).

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://phoenix.hexdocs.pm/overview.html
* Docs: https://phoenix.hexdocs.pm
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
