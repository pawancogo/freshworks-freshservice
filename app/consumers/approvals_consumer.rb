# frozen_string_literal: true

class ApprovalsConsumer < ApplicationConsumer
  ALLOWED_PAYLOAD_TYPES = %w[approval_create approval_update approval_destroy approval_set_update approval_set_create]

  def consume_message
    return unless ALLOWED_PAYLOAD_TYPES.include?(@event)
    Rails.logger.info("Approval Payload: #{payload.inspect}") # [TEMPORARY LOGS] Will BE REMOVED
    Rails.logger.info("Event type: #{@event.inspect}") # [TEMPORARY LOGS] Will BE REMOVED
    set_current_user if payload['actor']
    Karafka::Approval::SyncService.call(
      event: @event,
      model: payload['model_properties'],
      model_changes: payload.dig('changes', 'model_changes'),
      associations: payload['associations'],
      action_epoch: payload['action_epoch']
    )
  end

  private

  def set_current_user
    user = User.find_by(id: payload.dig('actor', 'id'))
    user.make_current if user.present? && !(user.system_user? && @event.eql?('approval_set_update'))
  end
end
