defmodule ObanHandover.Stalled do
  @moduledoc """
  Finds the rows whose job is gone.

  A job killed outright on its last attempt (a restart, a deploy, its timeout)
  runs no code to say so, and the row it worked on stays `queued` or `running`.
  A periodic worker lists the rows that have been quiet for a while, asks `live/4`
  which of them still have a job that could finish them, and fails the rest.
  """

  import Ecto.Query, only: [from: 2]

  @live ~w(available scheduled executing retryable)

  @doc """
  Those of `ids` that still have a job of `worker` that could go on (waiting,
  scheduled, executing or due a retry), read from the jobs' args under `key`.

  Options: `oban:` the Oban instance's name (default `Oban`).

      going_on = ObanHandover.Stalled.live(MyApp.RunReport, "report_id", Enum.map(quiet, & &1.id))
  """
  @spec live(module(), String.t(), [String.t()], keyword()) :: MapSet.t(String.t())
  def live(worker, key, ids, opts \\ [])
  def live(_worker, _key, [], _opts), do: MapSet.new()

  def live(worker, key, ids, opts) when is_atom(worker) and is_binary(key) and is_list(ids) do
    conf = Oban.config(Keyword.get(opts, :oban, Oban))

    MapSet.new(
      Oban.Repo.all(
        conf,
        from(job in Oban.Job,
          where:
            job.worker == ^inspect(worker) and job.state in ^@live and
              fragment("? ->> ?", job.args, type(^key, :string)) in ^ids,
          select: fragment("? ->> ?", job.args, type(^key, :string))
        )
      )
    )
  end
end
