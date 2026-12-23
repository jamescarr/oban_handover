alias ObanHandover.TestRepo

_ = TestRepo.__adapter__().storage_up(TestRepo.config())
{:ok, _} = TestRepo.start_link()
_ = Ecto.Migrator.up(TestRepo, 1, ObanHandover.TestRepo.AddOban, log: false)
Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)
ExUnit.start()
