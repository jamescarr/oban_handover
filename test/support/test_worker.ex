defmodule ObanHandover.TestWorker do
  @moduledoc false
  use Oban.Worker, max_attempts: 2

  @impl Oban.Worker
  def perform(_job), do: :ok
end
