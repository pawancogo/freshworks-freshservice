# frozen_string_literal: true
module Admin
  class ApiV1DeprecationNotificationMailer < ApplicationMailer
    include EmailHelper

    layout 'email_font'

    def notify_admin(admin, component_count)
      set_email_config
      headers = {
        subject: '[Action needed] Your Freshservice API v1 invocations will stop working after May 31, 2023',
        from: Account.current.default_friendly_email,
        to: admin&.email,
        sent_on: Time.zone.now,
        'Reply-to' => '',
        'Auto-Submitted' => 'auto-generated',
        'X-Auto-Response-Suppress' => 'DR, RN, OOF, AutoReply'
      }
      headers.merge!(make_header('API V1 Deprecation Notification', Account.current.id, NOTIFICATION))
      @admin = admin
      @wfa_list_link = "#{portal_or_account_url}/admin/automators"
      @pc_link = "#{portal_or_account_url}/account/edit"
      @wf_count_string = get_wf_count_string(component_count)
      @pc_count_string = get_pc_count_string(component_count)
      Rails.logger.info "API_V1_NOTIFICATION: Admin Email: #{admin&.email} wfa list link: #{@wfa_list_link} PC link: #{@pc_link} WF count: #{@wf_count_string} Pc count string: #{@pc_count_string}"
      mail(headers) do |part|
        part.html { render "api_v1_deprecation", formats: [:html] }
      end
    end

    def get_wf_count_string(component_count)
      wf_count_string = (component_count[:wf] > 10) ? ' 10+ workflow automators ' : (component_count[:wf] > 0) ? " #{component_count[:wf].to_s} workflow automators " : ''
      wf_count_string = (component_count[:wf] > 0 && component_count[:pc] > 0) ? "#{wf_count_string}, " : wf_count_string
      wf_count_string
    end

    def get_pc_count_string(component_count)
      (component_count[:pc] > 0) ? ' portal customisation ' : ''
    end
  end
end
