# frozen_string_literal: true
module ServiceBot
  class VaTestingUserNotificationWorker < BaseWorker
    sidekiq_options queue: :va_testing_notifications, retry: 1

    def perform(args)
      if args[:platform].eql?('support_portal')
        ServiceBot::VaTestingPortalNotifier.new(args).send_email
      elsif args[:channel_name].present?
        ServiceBot::VaTestingChannelScopeNotifier.new(args).send_email
      else
        ServiceBot::VaTestingDmScopeNotifier.new(args).send_email
      end
    end
  end
end
