# frozen_string_literal: true

module ServiceBot
  class VaActivationReminder
    include Helpdesk::Utils::LocaleMethods

    SLACK = "slack"
    MS_TEAMS = "ms_teams"
    GCHAT = "gchat"
    SUPPORT_PORTAL = "support_portal"
    def initialize(params)
      @params = params
      @account = Account.current
      @workspace_id = params[:workspace_id]
    end

    def call
      return unless testing_config_service.testing_mode_enabled? && reminder_count
      send_reminder_email
      set_next_activation_reminder
    end

    private

    def send_reminder_email
      admins.each do |agent|
        Itil::Notifier.send_with_sidekiq(:va_activation_reminder_email, @account, options(agent))
      end
    end

    def admins
      @admins ||= @account.admin_task_agents.uniq
    end

    def options(agent)
      body_content = {
        content: content,
        user_name: agent.name,
        platform: platform_name
      }
      body_content[:need_help] = need_help if platform.eql?(SUPPORT_PORTAL)

      {
        locale: set_user_locale(agent),
        subject: subject,
        recipient: agent.email,
        body: body_content
      }
    end

    def need_help
      (reminder_count > 2) ? I18n.t('integrations.portal_template.instructions.need_help_45days') : I18n.t('integrations.portal_template.instructions.need_help')
    end

    def content
      key =
        case reminder_count
        when 1 then 'body_15_days'
        when 2 then 'body_30_days'
        else 'body_45_days_or_later'
        end
      (platform.to_s == SUPPORT_PORTAL) ? I18n.t("integrations.portal_template.nudges.#{key}").html_safe : I18n.t("integrations.service_bot.va_testing.nudges.#{key}", platform: platform_name).html_safe
    end

    def subject
      key =
        case reminder_count
        when 1 then 'subject_15_days'
        when 2 then 'subject_30_days'
        else 'subject_45_days_or_later'
        end

      (platform.to_s == SUPPORT_PORTAL) ? I18n.t("integrations.portal_template.nudges.#{key}") : I18n.t("integrations.service_bot.va_testing.nudges.#{key}")
    end

    def set_next_activation_reminder
      testing_config_service.set_activation_reminder(reminder_count + 1) if reminder_count < 3
    end

    def reminder_count
      @reminder_count ||= @params[:reminder_count].to_i
    end

    def testing_config_service
      @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(params: {channel_type: platform, workspace_id: @workspace_id})
    end

    def platform
      @params[:platform]
    end

    def platform_name
      case platform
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
  end
end
