# frozen_string_literal: true
module ItilWebhook
  class WhaasCentralWorker < BaseWorker
    sidekiq_options queue: :whaas
    def perform(args)
      set_current_ws(args)
      params = args.deep_symbolize_keys!
      ItilWebhook::PushToCentral.new.perform_bulk(params)
    end
  end
end
