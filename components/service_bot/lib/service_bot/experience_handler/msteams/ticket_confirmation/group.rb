# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Group
  include ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::MessageHelper

  def initialize(params:)
    @account = Account.current
    @params = params
  end

  def call
    if conversational_support_enabled?
      post_ticket_create_message_in_channel
      post_ticket_card_in_dm
    else
      post_ticket_notification
    end
  end

  private

  def post_ticket_card_in_dm
    ServiceBot::Actions::PostMessage.new(payload: ticket_creation_message.teams_dm_payload).call
  end

  def post_ticket_notification
    ask_user_to_check_dm_in_channel
    send_ticket_created_notification
    ask_feedback
  end

  def ask_user_to_check_dm_in_channel
    ServiceBot::Actions::PostMessage.new(payload: ticket_confirmation_reference_group).call
  end

  def post_ticket_create_message_in_channel
    ServiceBot::Actions::PostMessage.new(payload: ticket_confirmation_in_channel).call
  end

  def ticket_confirmation_in_channel
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id },
      template: :simple_message_msteams,
      template_params: { message: I18n.t("answer_bot.ticket_confirmation", ticket_url: ticket_details.dig(:ticket_link), subject: ticket_details.dig(:subject).truncate(25), human_display_id: ticket_details[:human_display_id]), weight: 'Default' }
    ).teams_channel_payload
  end

  def ticket_details
    @_ticket_details ||= ticket.as_blueprint(view: :service_bot_ticket_confirmation, options: { notify_to: User.current }).deep_symbolize_keys!
  end
end
