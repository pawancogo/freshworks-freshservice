# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::ServiceRequest::SubmitHelpers
  include ServiceBot::MessageHelper
  def confirmation_payload_dm
    { ticket_id: @payload['ticket_id'], user_email: @payload['user_email'] }
  end

  def channel_context
    {
      channel_type: 'slack',
      channel_thread_id: private_metadata['parent_thread_id'],
      realm_workspace_id: workspace_id(@payload),
      group_id: private_metadata['group_id'],
      user_email: @payload[:user_email],
      dm_thread_id: private_metadata['parent_thread_id']
    }
  end

  def user_name
    @payload['app_users'].first['profile']['name']
  end

  def multi_turn_support_enabled?
    Account.current.multiturn_support_in_slack_channel? && Account.current.va_summarize_enabled?
  end

  def private_metadata
    @_private_metadata ||= JSON.parse(@payload['action_block']['payload']['view']['privateMetadata'])
  end

  def thread_id
    private_metadata['parent_thread_id']
  end

  def message
    I18n.t("answer_bot.slack.ticket_confirmation", ticket_url: "<#{ticket_url}|##{ticket_details.dig(:human_display_id)} (#{ticket.subject.truncate(25)})>")
  end

  def post_go_to_app_button_in_group
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_button_in_group_payload)
  end

  def go_to_app_button_in_group_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :slack_redirect_to_tab,
      template_params: { tab_url: ServiceBot::Slack::DeepLinkUrlHelper.tab_url('messages'), button_name: I18n.t('common.go_to_app'), ticket_url: ticket_url, human_display_id: ticket.human_display_id, add_private_message: true}
    ).channel_ephemeral_payload
  end

  def sr_created_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message,
      template_params: { message: success_message_for_user }
    ).dm_payload
  end

  def success_message_for_user
    ServiceBot::ViewHelper.random_description(
      'integrations.slack_template.sr_created',
      {
        homepage_link: ticket_url,
        item_name: @payload['item_name']
      }
    )
  end

  def ticket_url
    ticket.support_url
  end

  def ticket
    Helpdesk::Ticket.find_by(display_id: @payload['ticket_id'])
  end

  def dm_thread_support_enabled?
    Account.current.slack_dm_thread_support?
  end

  def ticket_card_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :ticket_confirmation_thread,
      template_params: ticket_details
    ).dm_payload
  end

  def ticket_details
    @_ticket_details ||= ticket.as_blueprint(view: :service_bot_ticket_confirmation, options:  { notify_to: User.current }).deep_symbolize_keys!
  end
end
