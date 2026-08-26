# frozen_string_literal: true

module Marketplace
  class MarketplaceAppMailer < ApplicationMailer
    include EmailHelper

    def send_marketplace_app_email(options)
      to_emails = (options[:to_role] == 'account_admins') ? Account.current.admin_task_agents.pluck(:email) : options[:to]
      headers = {
        to: to_emails,
        from: options[:from] || Account.current.default_friendly_email,
        subject: options[:subject],
        sent_on: Time.zone.now,
        'Reply-to': '',
        'Auto-Submitted': EmailHelper::AUTO_GENERATED,
        'X-Auto-Response-Suppress': EmailHelper::AUTO_REPLY,
        'X-App-Name': options[:app_name],
      }
      Rails.logger.info("Sending marketplace app email to #{options[:to]} with subject #{options[:subject]} from app #{options[:app_name]}")
      mail(headers) do |part|
        part.html { options[:body] }
      end
    end
  end
end
