# frozen_string_literal: true

class FreshPipeReSync < BaseWorker
  sidekiq_options queue: :to_fresh_pipe_re_sync

  def perform(args)
    custom_payload_type = args[:custom_payload_type]
    params = args[:params].deep_symbolize_keys!
    FreshpipeServices::PushToCentral.new(custom_payload_type).perform(params)
  end
end
