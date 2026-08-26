# frozen_string_literal: true
class SeedFixtureWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3

  def perform(args)
    Sharding.admin_select_shard_of(args[:current_account_id]) do
      set_current(args)
      Seeds::FixtureHandler.seed_all(args[:entity])
    end
  end

  private

  def set_current(args)
    Account.fetch_by_id(args[:current_account_id]).make_current
    Account.current.workspaces_from_cache_by_display_ids[args[:current_workspace_id]]&.make_current
  end
end
