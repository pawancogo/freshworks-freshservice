# frozen_string_literal: true
if Rails.env.test?
  class Workspace < ApplicationRecord
    after_create :run_multi_workspace_migration, if: -> { Account.current.more_than_one_workspace? }

    def run_multi_workspace_migration
      current_ws = Workspace.current
      MultiWorkspaceMigration.new.perform(account_id: Account.current.id)
    rescue
      # Ignored
    ensure
      current_ws&.make_current
    end
  end
end
