# frozen_string_literal: true
module Workato
  class AlertNotifier < ApplicationMailer
    layout 'email_font'

    include EmailHelper

    def send_mail(options)
      to_emails = options[:user_email].presence
      to_emails = Account.current.invoice_emails if options[:type] == Workato::Constants::ALERT_TYPES[2]
      return if to_emails.blank?
      Account.current.users.where(email: to_emails).select(:id, :email, :language).group_by(&:language).each do |language, users|
        to_email = users.map { |x| x.emails }
        I18n.locale = language || Account.current.language
        subject = get_subject(options)
        headers = build_headers(subject, to_email)
        mail(headers) do |part|
          part.text { render template: 'workato/connector_app_alert_mail', formats: [:text] }
          part.html { render template: 'workato/connector_app_alert_mail', formats: [:html] }
        end
      end
    end

    def build_headers(subject, to_email)
      headers = {
        subject: subject,
        to: to_email,
        from: Freshservice::Support.email,
        sent_on: Time.zone.now,
        'Reply-to': '',
        'Auto-Submitted': 'auto-generated',
        'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
      }
      headers.merge!(make_header(I18n.t('js_translations.connector_apps_messages.alerts_header'), Account.current.id))
      headers
    end

    def get_subject(options)
      case options[:type]
      when Workato::Constants::ALERT_TYPES[1]
        options[:recipe_paused] ? build_recipe_paused_template_data(options) : build_job_failed_template_data(options)
      when Workato::Constants::ALERT_TYPES[2]
        build_usage_alert_template_data(options)
      when Workato::Constants::ALERT_TYPES[3]
        build_recipe_activation_template(options)
      end
    end

    private

    def build_job_failed_template_data(options)
      @content = { type: options[:type], recipe: options[:recipe], recipe_id: options[:recipe_id], job_id: options[:job_id], error_type: options[:error_type], error_msg: options[:error_message], recipe_paused: options[:recipe_paused], dashboard_link: "https://#{Account.current.full_domain}/a/admin/connector-apps/#{options[:app_id]}" }
      "#{I18n.t('js_translations.connector_apps_messages.error_alert.job_failed_subject')}: #{options[:recipe]} #{options[:recipe_id]}"
    end

    def build_recipe_paused_template_data(options)
      @content = { recipe_paused: options[:recipe_paused], type: options[:type], recipe: options[:recipe], recipe_id: options[:recipe_id], error_count: options[:error_count], error_connector: options[:error_connector], error_source: options[:error_source], error_source_name: options[:error_source_name], error_id: options[:error_id], error_msg: options[:error_message], dashboard_link: "https://#{Account.current.full_domain}/a/admin/connector-apps/#{options[:app_id]}" }
      "#{I18n.t('js_translations.connector_apps_messages.error_alert.recipe_paused_subject')}: #{options[:recipe]} #{options[:recipe_id]}"
    end

    def build_usage_alert_template_data(options)
      invoice_email = Account.current.invoice_emails.first
      @content = { name: Account.current.users.find_by(email: invoice_email).first_name, type: options[:type], task_utilized_per: options[:task_utilized_percentage], remaining_tasks: options[:remaining_tasks], renewal_date: options[:renewal_date], account_url: "https://#{Account.current.full_domain}", subscription_url: Account.current.manage_subscription_url }
      case options[:task_utilized_percentage].to_i
      when 70, 80
        I18n.t('js_translations.connector_apps_messages.usage_alert.usage_subject_1', task_utilized_per: options[:task_utilized_percentage])
      when 90
        I18n.t('js_translations.connector_apps_messages.usage_alert.usage_subject_2', task_utilized_per: options[:task_utilized_percentage])
      else
        I18n.t('js_translations.connector_apps_messages.usage_alert.usage_subject_3')
      end
    end

    def build_recipe_activation_template(options)
      @content = { type: options[:type]}
      I18n.t('js_translations.connector_apps_messages.recipe_activation_alert.recipe_activation_subject')
    end
  end
end
