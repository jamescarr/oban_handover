defmodule ObanHandover.MixProject do
  use Mix.Project

  @version "0.1.1"
  @source_url "https://github.com/jamescarr/oban_handover"

  def project do
    [
      app: :oban_handover,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      description:
        "Hands the Oban jobs a stopping node could not finish to the nodes that stay, and finds the rows whose job is gone.",
      package: [
        licenses: ["Apache-2.0"],
        links: %{"GitHub" => @source_url},
        files: ~w(lib mix.exs README.md LICENSE .formatter.exs)
      ],
      source_url: @source_url,
      docs: [main: "ObanHandover", source_ref: "v#{@version}"]
    ]
  end

  def application, do: [extra_applications: [:logger]]

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  defp deps do
    [
      {:oban, "~> 2.18"},
      {:ecto_sql, "~> 3.10"},
      {:telemetry, "~> 1.0"},
      {:postgrex, ">= 0.0.0", only: :test},
      {:jason, "~> 1.4", only: :test},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end
end
