# frozen_string_literal: true

module Workspaces
  class UserCacheClearWorker < BaseWorker
    sidekiq_options queue: :workspace, retry: 1

    def perform(args)
      ::Workspaces::UserCacheClearHandler.call
    end
  end
end
