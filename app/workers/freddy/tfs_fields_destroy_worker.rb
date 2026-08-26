# frozen_string_literal: true

module Freddy
  # After Copilot addon removal: Central field destroys + ml_tfs cleanup (see TicketFieldSuggesterHelper).
  class TfsFieldsDestroyWorker < BaseWorker
    sidekiq_options queue: :copilot_tfs_fields_sync, retry: 1

    def perform(_args = {})
      Freddy::Central::TicketFieldSuggesterHelper.new.cleanup_ml_tfs_after_freddy_copilot_removed
    end
  end
end
