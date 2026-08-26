# frozen_string_literal: true

class ServiceBot::MsteamsAppRegistration
  include ServiceBot::AuthorizationHelper

  def initialize(installed_app:)
    @installed_app = installed_app
    @account = Account.current
  end

  def call
    register_to_freddy && register_to_channel
  end

  def error_messages
    errors.any? ? errors.full_messages.join(' \n') : I18n.t('flash.application.install.error')
  end

  private

  def register_to_channel
    return true unless msteams_v2_flag_disabled_or_freshid_v1?
    return true if channel_registerer.call
    handle_error
  end

  def channel_registerer
    @_channel_registerer ||= IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer.new(installed_app: @installed_app)
  end

  def handle_error
    Rails.logger.error("Error while registering with Channels, message: #{channel_registerer.response.body}")
    @installed_app.errors.add(:base, channel_registerer.errors)
    false
  end

  def register_to_freddy
    IntegrationServices::Services::Freddy::Updater.new(action: :install, application_name: 'msteams').call
  end

  def msteams_v2_flag_disabled_or_freshid_v1?
    (!@account.ms_teams_v2? || !@account.freshid_org_v2_enabled?)
  end

  def errors
    @installed_app.errors
  end
end
