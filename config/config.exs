import Config

if config_env() == :test do
  config :oban_handover, ObanHandover.TestRepo,
    username: System.get_env("PGUSER", "postgres"),
    password: System.get_env("PGPASSWORD", "postgres"),
    hostname: System.get_env("PGHOST", "localhost"),
    port: String.to_integer(System.get_env("PGPORT", "5432")),
    database: "oban_handover_test",
    pool: Ecto.Adapters.SQL.Sandbox

  config :logger, level: :warning
end
