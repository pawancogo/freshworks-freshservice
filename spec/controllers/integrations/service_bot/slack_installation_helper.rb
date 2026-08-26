# frozen_string_literal: true

module SlackInstallationHelper
  def installed_application
    @_installed_application ||= begin
      return service_bot_installed if service_bot_installed
      Account.current.installed_applications.create(application: application,
                                                    configs: {
      'inputs' => { 'channel_id' => 1234, 'version' => 3},
      'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true,
      'sr_approval' => true, 'change_approval' => true },
      'virtual_agent' => true
      })
    end
  end

  def application
    @_application ||= begin
      return slack_application if slack_application
      Integrations::Application.create(
        name: 'service_bot_slack',
        display_name: 'integrations.servicebot.slack.label',
        description: 'integrations.servicebot.slack.description',
        listing_order: 53,
        options: { direct_install: true,
                   auth_url: '/integrations/service_bot/slack/oauth',
                   edit_url: '/integrations/service_bot/slack/edit' },
        application_type: 'slack'
      )
    end
  end

  def service_bot_installed
    Integrations::InstalledApplication.find_by(application_id: application.id)
  end

  def slack_application
    Integrations::Application.find_by(name: 'service_bot_slack')
  end
end
