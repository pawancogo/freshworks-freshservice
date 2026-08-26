# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::TicketConfirmation::MessageHelper
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern
  def context
    {
      channel_type: 'slack',
      channel_thread_id: meta_data_context['parent_thread_id'],
      realm_workspace_id: @payload.dig('client', 'channel_unique_id'),
      group_id: meta_data_context['group_id'],
      user_email: @payload['user_email'],
      dm_thread_id: meta_data_context['ts']
    }
  end

  def post_confirmation_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: conversational_support_enabled? ? :simple_message_with_button : :simple_message,
      template_params: template_params
    ).channel_payload
  end

  def confirmation_payload
    { ticket_id: @payload['ticket_id'], user_email: @payload['user_email'] }
  end

  def template_params
    { message: message }
  end

  def meta_data_context
    @_meta_data_context ||= JSON.parse(@payload['action_block']['payload']['view']['privateMetadata'])
  end

  def user_name
    @payload['app_users'].first['profile']['name']
  end

  def post_confirmation_message_dm
    ServiceBot::Actions::ConfirmationMessage.new(payload: confirmation_payload).call
  end

  def delete_raise_ticket_payload
    ServiceBot::Actions::HooksPayloadFactory.new(params: @payload).delete_payload
  end

  def ask_feedback?
    meta_data_context['ask_feedback']
  end

  def post_go_to_app_button_in_group_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :slack_redirect_to_tab,
      template_params: { tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages'), button_name: I18n.t('common.go_to_app'), ticket_url: ticket_url, human_display_id: ticket.human_display_id, add_private_message: true }
    ).channel_ephemeral_payload
  end

  def ticket_url
    ticket.support_url
  end

  def ticket
    Helpdesk::Ticket.find_by(display_id: @payload['ticket_id'])
  end

  def message
    conversational_support_enabled? ? I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: "<#{ticket_url}|##{ticket_details.dig(:human_display_id)} (#{ticket.subject.truncate(25)})>") : I18n.t('answer_bot.templates.service_bot_ticket_confirmation')
  end

  def conversational_support_enabled?
    (Account.current.va_summarize_enabled? && Account.current.conversational_support_in_slack_channel?) || chat_ai_agent_deployed_in_account_level?
  end

  def dm_thread_support?
    @_dm_thread_support ||= (Account.current.slack_dm_thread_support? || chat_ai_agent_deployed_in_account_level?)
  end

  def ticket_reference_id(scope)
    {
      reference_id: dm_thread_support? ? ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket',  scope.downcase) : nil
    }
  end
  def save_thread_id
    ServiceBot::MessageDeliveredHandler::Notification.new(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": thread_id, "reference_id": ticket_reference_id(scope)[:reference_id] } }).call
  end

  def save_slack_meta_info
    ServicebotThread.non_auto_ticket.find_by(thread_id: thread_id, scope: "#{scope.downcase}_scope")&.update!(meta:{realm_id: meta_data_context['external_group_id'], realm_workspace_id: @payload.dig('client', 'channel_unique_id')})
  end

  def thread_id
    meta_data_context['ts'] || meta_data_context['parent_thread_id']
  end

  def scope
    @payload['action_block']['scope']
  end

  def ticket_confirmation_thread_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :ticket_confirmation_thread,
      template_params: ticket_details
    )
  end

  def ticket_details
    ticket.as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
  end

  def emoji_support?
    thread_id && meta_data_context['external_group_id']
  end

  private

  def channel_type_param
    'SLACK'
  end
end
