# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::NestedFieldChanged
  def initialize(params:)
    @params = params
    @account = Account.current
  end

  def call
    simple_view
  end

  private

  def simple_view
    {
      "type": 'VIEW_UPDATE',
      "view": ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal.new(params: @params).call
    }
  end
end
