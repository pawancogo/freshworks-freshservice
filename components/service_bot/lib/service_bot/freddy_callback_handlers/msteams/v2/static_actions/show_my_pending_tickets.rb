# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyPendingTickets
  include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::StaticActionsHelper

  def initialize(params:)
    @params = params
  end

  def call
    ask_user_to_check_dm_in_channel
    User.current.agent? ? post_agent_options_to_channels : show_requester_tickets
  end

  private

  def post_agent_options_to_channels
    ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowAgentOptions.new(params: @params, status: :pending).call
  end

  def show_requester_tickets
    ServiceBot::Msteams::MyTickets.new(params: @params, scope: :unresolved, status: :pending).call
  end
end
