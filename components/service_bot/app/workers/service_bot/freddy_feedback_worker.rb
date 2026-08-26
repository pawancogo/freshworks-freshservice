# frozen_string_literal: true

class ServiceBot::FreddyFeedbackWorker < BaseWorker
  sidekiq_options queue: :freddy_feedback

  def perform(args)
    @args = args.deep_symbolize_keys!
    Rails.logger.info("FREDDY_VALIDATION_FAILURE_PAYLOAD uuid: #{Thread.current[:message_uuid]} payload: #{central_payload}")
    FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
  end

  def central_blueprint_options
    {
      central_properties: @args[:feedback_data],
      payload_type: ServiceBot::Constants::FREDDY_FEEDBACK_PAYLOAD_TYPE,
      event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
      event_timestamp: @args[:feedback_data][:event_timestamp],
      action_epoch: @args[:feedback_data][:action_epoch],
      view: :v2
    }
  end

  def central_payload
    payload = CentralBlueprint.render_as_hash(@args[:feedback_data], central_blueprint_options)
    payload[:skip_payload_building] = true
    payload
  end
end
