# frozen_string_literal: true

module Ams
  class WorkspaceWorker < BaseWorker
    sidekiq_options queue: :ams_sync, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      WorkspaceService.new.public_send("#{args[:action]}_workspace", args)
    end
  end
end
