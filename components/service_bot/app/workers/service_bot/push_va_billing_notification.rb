# frozen_string_literal: true
module ServiceBot
  class PushVaBillingNotification
    include Helpdesk::Utils::LocaleMethods

    def initialize
      @account = Account.current
    end

    def call
      push_email_notification
      push_va_notification
    end

    private

    def push_email_notification
      admins.each do |agent|
        agent.make_current
        set_locale
        CustomMailer.post({
          cc: '',
          subject: I18n.t('answer_bot.templates.va_billing_email.subject'),
          from: @account.primary_email_config.friendly_email,
          to: [agent.email],
          content: email_body
        }).deliver_custom
      end
    end

    def push_va_notification
      admins.each do |agent|
        agent.make_current
        ServiceBot::Actions::PostMessage.new(payload: teams_notification_payload).call if @account.msteams_app
        ServiceBot::Actions::PostMessage.new(payload: slack_notification_payload).call if @account.slack_app
      end
    end

    def teams_notification_payload
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: { user_email: User.current.email, channel_type: 'ms_teams' },
        template: :simple_message_msteams,
        template_params: { message: I18n.t('answer_bot.templates.va_billing_bot_ms_teams_text', admin_name: User.current.name, url: Freshservice::Support.url), weight: 'Default' }
      ).teams_dm_payload
    end

    def slack_notification_payload
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: { user_email: User.current.email, channel_type: 'slack' },
        template: :simple_message,
        template_params: { message: I18n.t('answer_bot.templates.va_billing_bot_slack_text', admin_name: User.current.name, url: Freshservice::Support.url) }
      ).dm_payload
    end

    def admins
      @admins ||= @account.admin_task_agents
    end

    def email_body
      I18n.t('answer_bot.templates.va_billing_email.body', admin_name: User.current.name, url: Freshservice::Support.url)
    end

    def subscription_url
      @url ||= @account.subscription_url
    end
  end
end
