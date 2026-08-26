# frozen_string_literal: true
module ServiceBot
  class VaEnabledNotificationWorker < BaseWorker
    include Helpdesk::Utils::LocaleMethods
    sidekiq_options queue: :va_testing_notifications, retry: 1
    BATCH_SIZE = 30
    def perform(args)
      @platform  = args[:platform]
      send_email
    end

    private

    def send_email
      locale = set_locale
      recipient_emails.each_slice(BATCH_SIZE) do |recipients|
        options = {
          locale: locale,
          subject: subject,
          body:{
            platform: platform_name
          },
          recipients: recipients
        }
        Itil::Notifier.send_with_sidekiq(:va_org_wide_enablement_email, Account.current, options)
      end
    end

    def subject
      I18n.t('integrations.service_bot.va_testing.org_wide_enablement.subject')
    end

    def recipient_emails
      Account.current.users.where(active: true, blocked: false).where.not(email: nil).pluck(:email)
    end

    def platform_name
      @platform.eql?('slack') ? 'Slack' : 'Microsoft Teams'
    end
  end
end
