# frozen_string_literal: true

class ServiceBot::Channel::FreshchannelController < ServiceBot::ApplicationController
  skip_before_action :check_privilege, :load_object
  before_action :check_application
  FRESHCHANNEL_APP_FACTORY = {
    service_bot_slack: IntegrationServices::Services::ServiceBot::Slack,
    service_bot_gchat: IntegrationServices::Services::ServiceBot::Gchat
  }.with_indifferent_access

  def sync
    Rails.logger.info("Request-Trace-ID: #{request.headers['RequestID']} #{params['installer_email_id']}")
    if application.install
      render '/response', status: :created
    else
      @response_data = application.errors
      render '/response', status: :unprocessable_entity
    end
  end

  private

  # filters that renders or redirects
  def check_application
    return if FRESHCHANNEL_APP_FACTORY[params[:application]]
    @response_data = { "base": [ 'Application does not exist' ] }
    render '/response', status: :unprocessable_entity
  end
  # filters that renders or redirects

  def application
    @_application ||= FRESHCHANNEL_APP_FACTORY[params[:application]].new(params: params)
  end
end
