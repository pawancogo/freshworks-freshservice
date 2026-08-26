# frozen_string_literal: true
class WorkatoErrorAlertMailer < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def send_error_alert(options)
    set_email_config
    headers = build_headers(options)
    @account_id = options[:account_id]
    @recipe_name = options[:recipe_name]
    @recipe_id = options[:recipe_id]
    @error_message = options[:error_message]
    @job_id = options[:job_id]
    @dashboard_url = generate_dashboard_url

    mail(headers) do |format|
      format.html { render 'workato/error_alert_mail', formats: [:html] }
    end
  end

  private

  def build_headers(options)
    {
      to: options.dig(:email_info, :users),
      from: Account.current.default_friendly_email,
      subject: formatted_subject(options),
      sent_on: Time.zone.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge(make_header('Workato Error Alert', options[:account_id], TRANSACTION))
  end

  def formatted_subject(options)
    I18n.t('workato.email.error_alert.subject',
           recipe_name: options[:recipe_name],
           recipe_id: options[:recipe_id])
  end

  def generate_dashboard_url
    "#{Account.current.full_url}/ws/#{Workspace.primary_workspace_display_id}/a/admin/devops_tools"
  end
end
