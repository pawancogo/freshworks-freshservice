# frozen_string_literal: true
class FreddyFeedbackWorker < BaseWorker
  sidekiq_options queue: :freddy_feedback

  def perform(args)
    @args = args.deep_symbolize_keys!
    payload_version = @args[:payload_version] || Central::RuleSetConstant::PAYLOAD_VERSION[:default]
    FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload(payload_version))
  end

  def central_blueprint_options
    {
      central_properties: @args[:feedback_data].except(:feedback_type),
      payload_type: @args[:feedback_data][:feedback_type],
      event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
      event_timestamp: Time.now.utc.iso8601(3),
      action_epoch: Time.now.utc.to_f,
      view: :v2
    }
  end

  def central_payload(payload_version = Central::RuleSetConstant::PAYLOAD_VERSION[:default])
    payload = CentralBlueprint.render_as_hash(@args[:feedback_data], central_blueprint_options)
    payload[:skip_payload_building] = true
    payload[:payload_version] = payload_version
    payload
  end
end
