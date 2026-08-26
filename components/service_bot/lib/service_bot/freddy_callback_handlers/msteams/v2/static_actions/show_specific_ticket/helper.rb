# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Helper
  def ticket
    return if ticket_display_id.blank?
    @_ticket ||= (Account.current.tickets.permissible(User.current).find_by(display_id: ticket_display_id) || fetch_archived_entity(ticket_display_id, true))
  end

  def ticket_display_id
    match_data = query_text.upcase.match(/(?<type>INC|SR|CASE|QUERY|ISSUE|REQ|ALT)-(?<id>\d+)/)
    match_data[:id] if match_data.present?
  end

  def query_text
    @params[:responses].first[:keyword_query]
  end

  def valid_access?
    User.current.agent? && User.current.privilege?(:manage_tickets)
  end

  def ticket_not_found_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :text_message,
      template_params:  { message: I18n.t('answer_bot.ticket_not_found') }
    )
  end
end
