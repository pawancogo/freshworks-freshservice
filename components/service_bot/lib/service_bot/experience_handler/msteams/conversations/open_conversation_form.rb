# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm
  include ServiceBot::ExperienceHandler::Msteams::TicketFinder
  include ServiceBot::Actions::ButtonAccessHelper

  def initialize(params:, errors: nil)
    @params = params
    @error_message = errors
  end

  def call
    set_default_locale
    if conversation_access?
      open_conversation_form
    else
      error_view
    end
  end

  private

  def open_conversation_form
    ServiceBot::Actions::MessagePayloadFactory.new(
      template: :open_conversation_form,
      template_params: {
        reply_access: user_can_reply?,
        private_note_access: private_note_access?,
        ticket_id: ticket_display_id,
        conversations: conversations,
        error_message: @error_message,
        height: height,
        width: 'medium',
        default_locale: default_locale?,
        scope: @params[:action_block][:group_id] ? 'GROUP' : 'DM'
      }
    ).task_fetch_payload
  end

  def error_view
    ServiceBot::Actions::MessagePayloadFactory.new(
      template: :_error_card,
      template_params: {
        message: ticket.archive_ticket? ? I18n.t('answer_bot.cant_perform_action_on_archived_ticket') : I18n.t('answer_bot.templates.ticket_no_access')
      }
    ).task_fetch_payload
  end

  def conversation_access?
    user_can_reply? || private_note_access?
  end

  def user_can_reply?
    (User.current.agent? && User.current.privilege?(:reply_ticket)) || (User.current.customer? && User.current.customer_ticket_reply_permission?(ticket: ticket))
  end

  def conversations
    @_conversation_helper ||= ServiceBot::ExperienceHandler::Msteams::RecentConversations.new(notes: notes).recent_conversations
  end

  def notes
    ticket.conversation_with_sources_included(source: %w[note email]).reverse
  end

  def height
    'medium' if conversations.length > 1
  end

  def private_note_access?
    User.current.agent? && ticket.accessible_in_helpdesk?(User.current)
  end

  def default_locale?
    @params.dig(:action_block, :payload, :value, :data, :action_id).eql?('FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP') || (payload['default_locale'] == true)
  end

  def set_default_locale
    return unless default_locale?
    I18n.locale = I18n.default_locale
  end
end
