# frozen_string_literal: true
module Billing
  class FreshPipeSubscriptionCreate < BaseWorker
    sidekiq_options queue: :to_fresh_pipe_ubx, retry: 3
    def perform(args)
      central_hash = CentralBlueprint.render_as_hash({}, construct_actor_payload)
      central_hash.merge!(UbxCentralBlueprint.render_as_hash(Account.current, {view: :central_skeleton, misc: args}))
      Rails.logger.tagged("CENTRAL-UBX-DATA-#{Account.current.id}") { Rails.logger.info("params: #{central_hash.inspect}") }
      central_hash[:skip_payload_building] = true
      freshpipe_service = FreshpipeServices::PushToCentral.new(nil)
      freshpipe_service.perform(central_hash.deep_symbolize_keys!)
    end

    private

    def construct_actor_payload
      action_epoch_time = Time.now.utc
      {
        accept: true,
        payload_type: 'subscription_create',
        event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
        event_timestamp: action_epoch_time.iso8601(3),
        action_epoch: action_epoch_time.to_f,
        view: :v2
      }
    end
  end
end
