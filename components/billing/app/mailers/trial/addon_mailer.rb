# frozen_string_literal: true
module Trial
  class AddonMailer < ApplicationMailer
    include EmailHelper

    layout 'email_font'

    attr_reader :email_action, :addon_id, :email_type, :buisness_agents

    def send_notification(args, email_type)
      @account = current_account
      @account_url = "#{current_account.url_protocol}://#{current_account.host}"
      @email_action = args[:email_action]
      @addon_id = args[:addon_id]
      @email_type = email_type
      @buisness_agents = args[:business_agents]
      send_notification_email
    end

    private

    def send_notification_email
      send("send_notification_to_#{email_type}")
    end

    def send_notification_to_support
      subject = Trial::AddonEmailConstants::SUPPORT_TEMPLATE[addon_id][email_action][:subject].call(current_account)
      params = construct_email_params(AppConfig['try_higher_plan_email'][Rails.env], 'explore.plan@freshservice.com', '', subject)
      @admin_email = current_account.admin_email
      @full_time_agents_count = current_account.full_time_agents.count
      @subscription = current_account.subscription_from_cache
      sending_email(params)
    end

    def send_notification_to_business_agents
      return if buisness_agents.blank?
      to_email = buisness_agents.map(&:email).join(',')
      subject = Trial::AddonEmailConstants::BUSINESS_AGENTS_TEMPLATE[addon_id][email_action][:subject]
      params = construct_email_params(to_email, Freshservice::Support.email, Freshservice::Support.email, subject)
      sending_email(params)
    end

    def send_notification_to_admins
      subject = Trial::AddonEmailConstants::ADMIN_TEMPLATE[addon_id][email_action][:subject]
      params = construct_email_params(account_admins_email, Freshservice::Support.email, Freshservice::Support.email, subject)
      sending_email(params)
    end

    def construct_email_params(to_email, from_email, reply_to, subject)
      {
        to_email: to_email,
        from_email: from_email,
        reply_to: reply_to,
        subject: subject,
        template: Trial::AddonEmailConstants::TEMPLATE[email_type.to_sym][addon_id][email_action][:template]
      }
    end

    def account_admins_email
      current_account.account_managers.map(&:email).join(',')
    end

    def sending_email(options = {})
      mail(header_details(options)) do |part|
        part.html { render options[:template], formats: [:html] }
      end
    end

    def header_details(options)
      header = {
        subject: options[:subject],
        from: options[:from_email],
        to: options[:to_email],
        sent_on: Time.zone.now,
        'Reply-to' => options[:reply_to],
        'Auto-Submitted' => AUTO_GENERATED,
        'X-Auto-Response-Suppress' => AUTO_REPLY
      }
      header.merge!(make_header('Trial Addon', current_account.id))
    end

    def current_account
      @current_account ||= Account.current
    end
  end
end
