# frozen_string_literal: true

module Workspaces
  class DeactivationWorker < BaseWorker
    sidekiq_options queue: :delete_workspace

    def perform(args)
      ::Workspaces::DeactivationHandler.call(workspace_id: args[:workspace_id])
    end
  end
end
