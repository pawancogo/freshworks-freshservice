# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyTickets::Dm
  include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::StaticActionsHelper

  def initialize(params:)
    @params = params
  end

  def call
    User.current.agent? ? post_agent_options_to_channels : show_requester_tickets
  end

  private

  def post_agent_options_to_channels
    ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowAgentOptions.new(params: @params, status: :open).call
  end

  def show_requester_tickets
    ServiceBot::Msteams::MyTickets.new(params: @params, scope: :unresolved, status: :open).call
  end
end
