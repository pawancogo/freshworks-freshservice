# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  def payload
    @_payload ||= @params.dig(:action_block, :payload, :value, :data)
  end

  def payload_value
    @params.dig(:action_block, :payload, :value)
  end

  def payload_type
    @params[:action_block][:payload_type]
  end

  def view_id
    @_view_id ||= @params.dig(:action_block, :payload, :replyToId) || payload[:replyToId]
  end

  def email_id
    User.current.email
  end

  def channel_id
    @params[:action_block][:group_id]
  end

  def team_id
    @params.dig(:action_block, :group_parent_id)
  end

  def realm_thread_id
    @params[:action_block][:payload][:conversation][:id].split('=')[-1]
  end
end
