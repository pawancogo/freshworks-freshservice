# frozen_string_literal: true

module Workspaces
  class SyncAssociationsWorker < BaseWorker
    sidekiq_options queue: :delete_workspace

    def perform(args)
      ::Workspaces::SyncAssociationsHandler.call(workspace_id: args[:workspace_id])
    end
  end
end
