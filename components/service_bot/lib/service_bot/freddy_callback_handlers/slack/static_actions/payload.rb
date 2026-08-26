# frozen_string_literal: true

module ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Payload
  include ServiceBot::Message::Scope
  include ServiceBot::Message::Slack::StreamingMessageHandler
  TEMPLATE_MAP = {
    educate_user: :educate_user, # 'help'
    greeting_with_educate_user: :greeting_with_educate_user, # 'hi' 'answer_bot.slack.greeting_with_educate_user'
    report_incident: :static_raise_a_ticket # 'raise a ticket'
  }.with_indifferent_access
  TEMPLATE_MAP.default = :goto_home_page # 'show my tickets'

  def post_message
    if Account.current.mee_slack_streaming? && dm_scope?
      post_or_update_message(message_payload)
    else
      ServiceBot::Actions::PostMessage.new(payload: message_payload).call
    end
  end

  def message
    conv_summary_from_freddy if action.eql?('report_incident')
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
      template: template,
      template_params: template_params
    )
  end

  def template
    TEMPLATE_MAP[action]
  end

  def action
    @params[:responses][0][:intent_meta][:action]
  end

  def template_params
    {
      user_name: user_name,
      trace_id: trace_id,
      query_text: @params[:query_text][0..500],
      conversation_id: conversation_id
    }
  end

  def user_name
    User.current.name
  end

  def trace_id
    @params[:message_id]
  end

  def conversation_id
    @params[:conversation_id]
  end

  def conv_summary_from_freddy
    ServiceBot::Freddy::ConvSummary.new( params: @params ).call
  end
end
