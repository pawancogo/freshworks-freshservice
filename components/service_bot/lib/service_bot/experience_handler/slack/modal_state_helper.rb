# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  private

  def selected_option(block_id)
    state[block_id].values.first.dig('selectedOption', 'value')
  end

  def textbox_value(block_id)
    state[block_id].values.first['value']
  end

  def checkbox_value(block_id)
    state[block_id].values.first['selectedOptions'].first['value']
  end

  def datepicker_value(block_id)
    state[block_id].values.first['selectedDate']
  end

  def ticket_type_value(block_id)
    state[block_id].values.first['selectedOption']['text']['text']
  end

  def state
    @_state ||= @params.dig('action_block', 'payload', 'view', 'state', 'values')
  end

  def hash
    @params.dig('action_block', 'payload', 'view', 'hash')
  end

  def payload_type
    @params[:action_block][:payload_type]
  end

  def message_text
    return unless @params.dig(:action_block, :payload, :message)
    add_user_mentions(@params.dig(:action_block, :payload, :message, :text).gsub(ServiceBot::MESSAGE_LINK_SEARCH_REGEX, ServiceBot::MESSAGE_LINK_TAG_MODIFIER).gsub(ServiceBot::MESSAGE_SLACK_CHANNEL_NAME_SEARCH_REGEX) { |_match| ($1) ? '#' + $1 : '' }.squish)
  end

  def message_action_query_text
    elements = @params.dig("action_block", "payload", "message", "blocks", 0, "elements", 0, "elements")
    elements&.select { |e| e["type"] == "text" }&.map { |e| e["text"] }&.join&.strip || ""
  end

  def app_user_email
    @params[:app_users].first[:profile][:profile_unique_id]
  end

  def actionee_email
    @params[:actionee_user][:profile][:profile_unique_id] if @params[:actionee_user] && !bot_message
  end

  def bot_message
    @params.dig(:actionee_user, :profile, :is_bot)
  end

  def preserved_context
    @_preserved_context ||= (private_metadata.presence || button_action_value)
  end

  def button_action_value
    value = gchat_card_parameter_json || (actions && actions.first[:value])
    return {} unless value
    JSON.parse(value)
  rescue JSON::ParserError
    {}
  end

  def gchat_card_parameter_json
    return unless @params[:channel_type].to_s == 'GCHAT'

    ServiceBot::ExperienceHandler::Gchat::CardClickPayload.raw_json_string(@params)
  end

  def actions
    @params.dig(:action_block, :payload, :actions)
  end

  def private_metadata
    metadata = @params.dig(:action_block, :payload, :view, :privateMetadata)
    metadata ? JSON.parse(metadata) : {}
  end

  def conversation?
    @params[:additional_data].present?
  end

  def parent_message_ts
    @params.dig(:action_block, :payload, :message, :threadTs) || @params.dig(:action_block, :payload, :container, :threadTs)
  end

  def slack_channel_id
    @params.dig(:action_block, :payload, :channel, :id)
  end

  def channel_id
    @params.dig(:client, :channel_id)
  end

  def action_id
    @params[:action_block][:action_id]
  end

  def radio_button_value
    JSON.parse(actions[0][:selectedOption][:value])
  end

  def user_oauth_done?
    @params[:app_users].first[:profile][:is_oauth_done] == 1
  end
end
