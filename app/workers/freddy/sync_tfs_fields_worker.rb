# frozen_string_literal: true

module Freddy
  class SyncTfsFieldsWorker < BaseWorker
    sidekiq_options queue: :copilot_tfs_fields_sync, retry: 1

    def perform(_args = {})
      Freddy::Central::TicketFieldSuggesterHelper.new.sync_tfs_fields
    end
  end
end
