# ObanHandover

Hands the Oban jobs a stopping node could not finish to the nodes that stay, and finds the rows whose job is gone.

When a node stops (a deploy, a restart) Oban gives its running jobs 15 seconds. A job still running then would stay `executing` until Lifeline rescues it two hours later, and whatever the job works on would say it is being worked on all that time. Oban names those jobs in `[:oban, :queue, :shutdown]`; `ObanHandover` makes each `available` again at once, so the new release runs it from the start, and gives back the attempt the stop took (as Oban's snooze does): a deploy is not the job's failure.

## Installation

```elixir
def deps do
  [
    {:oban_handover, github: "jamescarr/oban_handover", tag: "v0.1.1"}
  ]
end
```

## Usage

Add `ObanHandover` to the supervision tree and list it before `Oban`, so that it stops after it:

```elixir
children = [
  MyApp.Repo,
  ObanHandover,
  {Oban, Application.fetch_env!(:my_app, Oban)}
]
```

The repo and prefix are those of the `Oban.Config` in the shutdown event; nothing is configured.

`ObanHandover.Stalled` finds the rows whose job is gone. A job killed outright on its last attempt runs no code to say so, and the row it worked on stays `queued` or `running`. From a periodic worker:

```elixir
quiet = MyApp.quiet_reports()

going_on =
  ObanHandover.Stalled.live(MyApp.RunReport, "report_id", Enum.map(quiet, & &1.id))

quiet
|> Enum.reject(&MapSet.member?(going_on, &1.id))
|> Enum.each(&MyApp.fail/1)
```

`live/4` returns those ids that still have a job of the worker that could go on (available, scheduled, executing or retryable), read from the jobs' args under the given key. Pass `oban: name` for an Oban instance other than `Oban`.

## License

Apache-2.0
