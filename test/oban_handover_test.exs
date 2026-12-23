defmodule ObanHandoverTest do
  # Shared sandbox (async: false): ObanHandover writes through this test's connection.
  use ExUnit.Case, async: false
  use Oban.Testing, repo: ObanHandover.TestRepo

  import Ecto.Query

  alias ObanHandover.TestRepo
  alias ObanHandover.TestWorker

  @moduletag :capture_log

  @event [:oban, :queue, :shutdown]

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(TestRepo)
    Ecto.Adapters.SQL.Sandbox.mode(TestRepo, {:shared, self()})
    start_supervised!(ObanHandover)
    start_supervised!({Oban, name: StoppingOban, repo: TestRepo, testing: :manual})

    executing = job(state: "executing", attempt: 1)
    completed = job(state: "completed", attempt: 1)
    %{executing: executing, completed: completed}
  end

  test "a job cut off by the stop runs again once Oban has stopped, its attempt given back",
       context do
    %{executing: executing, completed: completed} = context

    # This node's Oban, which stops just after the event, and the jobs it runs with it.
    shut_down(StoppingOban, [executing.id, completed.id])
    assert %{state: "executing"} = TestRepo.reload!(executing)

    stop_supervised!(StoppingOban)
    _ = :sys.get_state(ObanHandover)

    assert %{state: "available", attempt: 1, max_attempts: 3} = TestRepo.reload!(executing)
    assert %{state: "completed", max_attempts: 2} = TestRepo.reload!(completed)
  end

  test "a queue that drained in time changes nothing", context do
    %{executing: executing, completed: completed} = context

    shut_down(StoppingOban, [])

    assert %{state: "executing", max_attempts: 2} = TestRepo.reload!(executing)
    assert %{state: "completed", max_attempts: 2} = TestRepo.reload!(completed)
  end

  # The analysis queue of Oban `name` stops with `orphaned` still running, as Oban reports it.
  defp shut_down(name, orphaned) do
    :telemetry.execute(@event, %{elapsed: 15_000}, %{
      conf: Oban.config(name),
      orphaned: orphaned,
      queue: "analysis"
    })

    _ = :sys.get_state(ObanHandover)
  end

  # A TestWorker job (two attempts) left in `state`.
  defp job(changes) do
    job = Oban.insert!(StoppingOban, TestWorker.new(%{"row_id" => Ecto.UUID.generate()}))
    TestRepo.update_all(from(j in Oban.Job, where: j.id == ^job.id), set: changes)
    job
  end
end
