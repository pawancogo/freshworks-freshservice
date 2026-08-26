# frozen_string_literal: true

module Freddy
  class RemoveTfsConfigFieldsWorker < BaseWorker
    sidekiq_options queue: :copilot_tfs_fields_sync, retry: 1

    def perform(_args = {})
      subscription = Account.current&.subscription
      return unless subscription

      Freddy::RemoveTfsConfigFieldsService.new(subscription).call
    end
  end
end
