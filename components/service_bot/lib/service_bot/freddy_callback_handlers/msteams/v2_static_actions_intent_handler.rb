# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::V2StaticActionsIntentHandler
  ACTION_HANDLER = {
    show_specific_ticket: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket,
    show_my_tickets: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyTickets,
    show_my_closed_tickets: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyClosedTickets,
    show_my_pending_tickets: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyPendingTickets,
    educate_user: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::EducateUser,
    greeting_with_educate_user: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser,
    report_incident: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ReportIncident,
    show_my_approvals: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyApprovals,
    filter_my_tickets: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::FilterMyTickets
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    ACTION_HANDLER[action].new(params: @params).call
  end

  private

  def action
    @params[:responses].first[:intent_meta][:action]
  end
end
