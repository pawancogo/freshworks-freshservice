# frozen_string_literal: true

module Admin
  class FreshplugDeprecationConfigurationsController < ApiApplicationController
    include SecurityNotification
    CREATE_FIELDS = %w(support_help_needed custom_ssl)
    attr_writer :http_ssl

    skip_before_action :build_object, only: :create
    before_action :occasional_agent?, :deprecation_of_freshplugs_custom_ssl_exists?, only: :create

    def create
      @http_ssl = params['custom_ssl']
      if check_add_agent_user_id
        save_user_ids
      else
        save_agent_details unless agent_accepted
      end
      head :accepted
    end

    private

    def validate_params
      params[cname].permit(*CREATE_FIELDS)
      validation = Admin::FreshplugDeprecationConfigurationsValidation.new(params)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def deprecation_of_freshplugs_custom_ssl_exists?
      access_denied unless FreshplugDeprecation.exists?(current_account.id) || HttpSslDeprecation.exists?(current_account.id)
    end

    def occasional_agent?
      access_denied if current_user.occasional_agent?
    end

    def save_agent_details
      params['support_help_needed'] ? send_support_email : send_confirmation_email
      deprecation_data = acceptance_details
      agent_data = {
        agent_accepted: true,
        id: current_user.id,
        email: current_user.email,
        name: current_user.name,
        agent_agreement_time: Time.now.utc,
        support_help_needed: params['support_help_needed']
      }
      if @http_ssl
        HttpSslDeprecation.remove(current_account.id)
        deprecation_data.merge!(agent_data)
        HttpSslDeprecation.set(current_account.id, deprecation_data)
      else
        FreshplugDeprecation.remove(current_account.id)
        deprecation_data.merge!(agent_data)
        FreshplugDeprecation.set(current_account.id, deprecation_data)
      end
    end

    def save_user_ids
      key = Redis::RedisKeys.key(:http_ssl_migration_user_ids, current_account.id)
      BaseRedis.sadd(key, current_user.id)
    end

    def agent_accepted
      acceptance_details['agent_accepted'].present?
    end

    def check_add_agent_user_id
      acceptance_details['ssl_bucket1'].present?
    end

    def acceptance_details
      if @http_ssl
        @acceptance_details ||= HttpSslDeprecation.get(current_account.id)
      else
        @acceptance_details ||= FreshplugDeprecation.get(current_account.id)
      end
    end

    def send_support_email
      if @http_ssl
        CustomMailer.send_with_sidekiq(:send_support_email_for_httpssl_alternatives, Account.current, current_user)
      else
        CustomMailer.send_with_sidekiq(:send_support_email_for_freshplug_alternatives, Account.current, current_user)
      end
    end

    def send_confirmation_email
      account_admins_emails = current_account.roles.account_admin_role.users.map(&:email)
      to_emails = account_admins_emails.include?(current_user.email) ? account_admins_emails : account_admins_emails + [current_user.email]
      return if @http_ssl
      subject = 'mailer_notifier.security_notification.freshplug_deprecation.subject'
      template = 'freshplug_deprecation_agent_alert'
      model_changes = { deprecation_time: deprecation_time }
      notify_admins(current_user, subject, template, model_changes, { to_emails: to_emails })
    end

    def deprecation_time
      Date.parse(acceptance_details['deprecation_time'])
    end
  end
end
