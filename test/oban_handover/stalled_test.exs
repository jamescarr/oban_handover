defmodule ObanHandover.StalledTest do
  use ExUnit.Case, async: false

  import Ecto.Query

  alias ObanHandover.Stalled
  alias ObanHandover.TestRepo
  alias ObanHandover.TestWorker

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(TestRepo)
    Ecto.Adapters.SQL.Sandbox.mode(TestRepo, {:shared, self()})
    start_supervised!({Oban, name: StoppingOban, repo: TestRepo, testing: :manual})
    :ok
  end

  test "lists the ids that still have a job that could go on" do
    for {row, state} <- [{"a", "discarded"}, {"b", "retryable"}, {"c", "scheduled"}] do
      job = Oban.insert!(StoppingOban, TestWorker.new(%{"row_id" => row}))
      TestRepo.update_all(from(j in Oban.Job, where: j.id == ^job.id), set: [state: state])
    end

    assert Stalled.live(TestWorker, "row_id", ~w(a b c d), oban: StoppingOban) ==
             MapSet.new(~w(b c))

    assert Stalled.live(TestWorker, "row_id", []) == MapSet.new()
  end
end
