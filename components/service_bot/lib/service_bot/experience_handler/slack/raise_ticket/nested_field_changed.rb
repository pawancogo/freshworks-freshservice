# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::NestedFieldChanged
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    set_current_workspace
  end

  def call
    simple_view
  end

  private

  def simple_view
    {
      "type": 'VIEW_UPDATE',
      "view": ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: @params).call
    }
  end
end
