# frozen_string_literal: true

module GchatInstallationHelper
  def gchat_application
    @_gchat_application ||= Integrations::Application.find_by(name: 'service_bot_gchat') || Integrations::Application.create!(
      name: 'service_bot_gchat',
      display_name: 'integrations.servicebot.gchat.label',
      description: 'integrations.servicebot.gchat.description',
      account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID,
      listing_order: 54,
      options: {
        direct_install: true,
        auth_url: '/integrations/service_bot/gchat/oauth',
        edit_url: '/a/admin/gchat/settings'
      },
      application_type: 'gchat'
    )
  end

  def installed_application
    @_installed_application ||= begin
      existing = Integrations::InstalledApplication.find_by(application_id: gchat_application.id, account_id: Account.current.id)
      return existing if existing

      Account.current.installed_applications.create!(
        application: gchat_application,
        configs: {
          'notifications' => {
            'ticket_status_change' => true,
            'ticket_reply' => true,
            'sr_approval' => true,
            'change_approval' => true
          },
          'virtual_agent' => true,
          'version' => ServiceBot.gchat_install_version,
          'channel_id' => 12_345
        }
      )
    end
  end
end
