defmodule ObanHandover do
  @moduledoc """
  Hands the Oban jobs a stopping node could not finish to the nodes that stay.

  When a node stops (a deploy, a restart) Oban gives its running jobs 15
  seconds. A job still running then would stay `executing` until Lifeline rescues
  it two hours later, and whatever the job works on would say it is being worked
  on all that time. Oban names those jobs in `[:oban, :queue, :shutdown]`; this
  server makes each `available` again at once, so the new release runs it from
  the start, and gives back the attempt the stop took (as Oban's snooze does): a
  deploy is not the job's failure.

  Oban emits the event from a process it kills 10 ms later, so the handler only
  passes the jobs on; this server, which stops after Oban, writes them. It writes
  once Oban has stopped, and with it the jobs it was still running when the
  event came: a job is never `available` to another node while it still runs on
  this one.

  ## Use

  Add it to the host's supervision tree and list it before `Oban`, so that it
  stops after it. That is the one rule of use:

      children = [
        MyApp.Repo,
        ObanHandover,
        {Oban, Application.fetch_env!(:my_app, Oban)}
      ]

  The repo and prefix to write with are those of the `Oban.Config` in the event,
  so there is nothing to configure.

  `ObanHandover.Stalled` is its companion for the rows a job works on: it finds
  those that have no job left that could finish them.
  """

  use GenServer

  import Ecto.Query, only: [from: 2]

  require Logger

  @event [:oban, :queue, :shutdown]

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl GenServer
  def init(nil) do
    # Its own stop then waits behind a handover already passed on.
    Process.flag(:trap_exit, true)
    :ok = :telemetry.attach(__MODULE__, @event, &__MODULE__.handle_event/4, nil)
    # Handovers waiting for Oban to stop, by monitor.
    {:ok, %{}}
  end

  @impl GenServer
  def terminate(_reason, waiting) do
    :telemetry.detach(__MODULE__)
    Enum.each(waiting, fn {_ref, {ids, queue, conf}} -> hand_over(ids, queue, conf) end)
  end

  @doc false
  def handle_event(@event, _measurements, %{orphaned: [_ | _] = ids} = meta, _config) do
    # Resolved here, while the queue that emits the event still keeps Oban's
    # supervisor alive: this process is killed 10 ms later.
    oban = Oban.whereis(meta.conf.name)
    GenServer.cast(__MODULE__, {:hand_over, ids, meta.queue, meta.conf, oban})
  end

  def handle_event(@event, _measurements, _metadata, _config), do: :ok

  @impl GenServer
  def handle_cast({:hand_over, ids, queue, conf, oban}, waiting),
    do: {:noreply, Map.put(waiting, Process.monitor(oban), {ids, queue, conf})}

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _oban, _reason}, waiting) do
    {{ids, queue, conf}, waiting} = Map.pop!(waiting, ref)
    hand_over(ids, queue, conf)
    {:noreply, waiting}
  end

  defp hand_over(ids, queue, conf) do
    {count, _} =
      Oban.Repo.update_all(
        conf,
        from(job in Oban.Job, where: job.id in ^ids and job.state == "executing"),
        set: [state: "available"],
        inc: [max_attempts: 1]
      )

    Logger.warning("Handed #{count} unfinished job(s) of the #{queue} queue to another node")
  end
end
