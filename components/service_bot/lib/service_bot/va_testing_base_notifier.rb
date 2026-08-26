# frozen_string_literal: true
module ServiceBot
  class VaTestingBaseNotifier
    include Helpdesk::Utils::LocaleMethods

    SLACK = "slack"
    MS_TEAMS = "ms_teams"
    GCHAT = "gchat"
    SUPPORT_PORTAL = "support_portal"
    def initialize(params)
      @params = params
    end

    def send_email
      users.each do |user|
        Itil::Notifier.send_with_sidekiq(:va_test_user_onboarding_email, Account.current, options(user))
      end
    end

    protected

    def options(user)
      {
        locale: set_user_locale(user),
        subject: subject,
        recipient: user.email,
        body: body(user),
        scope: scope_name
      }
    end

    def body(user)
      {
        user_name: user.name,
        platform: platform_name,
        channel_name: channel_name
      }
    end

    def users
      Account.current.users.where(id: @params[:users])
    end

    def platform
      @params[:platform]
    end

    def platform_name
      case platform&.to_s&.downcase
      when SLACK
        'Slack'
      when MS_TEAMS
        'Microsoft Teams'
      when GCHAT
        'Google Chat'
      when SUPPORT_PORTAL
        'support_portal'
      end
    end

    def channel_name
      @params[:channel_name]
    end
  end
end
