defmodule ObanHandover.TestRepo do
  @moduledoc false
  use Ecto.Repo, otp_app: :oban_handover, adapter: Ecto.Adapters.Postgres
end
