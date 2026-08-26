# frozen_string_literal: true
module InstanceManagement
  class ConfigSetNotifier < ApplicationMailer
    layout 'email_font'

    # Define a whitelist of permitted templates
    PERMITTED_TEMPLATES = %w(import_notifier ws_import_notifier).freeze

    def send_mail(params)
      headers = {
        subject: params[:subject],
        to: params[:to_email],
        from: Freshservice::Support.email,
        sent_on: Time.zone.now,
        'Auto-Submitted': 'auto-generated',
        'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
      }
      sanitize_params(params)
      template_name = params.delete(:template_name)
      mail(headers) do |part|
        part.html { render "instance_management/#{template_name}", locals: params, formats: [:html] }
      end if PERMITTED_TEMPLATES.include?(template_name)
    end

    def sanitize_params(params)
      params.map do |key, value|
        params[key] = RailsFullSanitizer.sanitize(value)
      end
    end
  end
end
