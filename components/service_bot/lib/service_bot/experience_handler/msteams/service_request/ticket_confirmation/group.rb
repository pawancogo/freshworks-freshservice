# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::ExperienceHandler::Msteams::ServiceRequest::Helper

  def initialize(params:)
    @params = params.with_indifferent_access
  end

  def call
    if conversational_support_enabled?
      post_ticket_confirmation_message_in_channel
    else
      ask_user_to_check_dm_in_channel
      post_ticket_created_confirmation_message_in_dm
    end
  end

  private

  def post_ticket_created_confirmation_message_in_dm
    ServiceBot::Msteams::Notifications::TicketUpdateNotification.new({ message: I18n.t('answer_bot.sr_created'), ticket: ticket, user_email: profile_unique_id, ext_conversation_id: @params[:ext_conversation_id], ext_conversation_type: @params[:ext_conversation_type] }).call
  end

  def ask_user_to_check_dm_in_channel
    ServiceBot::Actions::PostMessage.new(payload: ticket_confirmation_reference_group).call
  end

  def ticket_confirmation_reference_group
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id },
      template: :group_ticket_create_reference,
      template_params: { message: I18n.t("answer_bot.ticket_created_reference", ticket_url: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket), human_display_id: ticket.human_display_id), message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url }
    ).teams_channel_payload
  end

  def post_ticket_confirmation_message_in_channel
    params = { message: I18n.t("answer_bot.sr_created"), ticket: ticket, item_name: item.name, group_id: channel_id, channel_thread_id: realm_thread_id, ext_conversation_id: @params[:ext_conversation_id], ext_conversation_type: @params[:ext_conversation_type] }
    ServiceBot::Msteams::SrCreatedMessage.new(params: params).call
  end

  def conversational_support_enabled?
    Account.current.conversational_support_in_msteams_channel? && Account.current.va_summarize_enabled?
  end
end
