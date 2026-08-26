# frozen_string_literal: true
class Cmdb::ProbeMailer < ApplicationMailer

	layout "email_font"
  include DateTimeFormatter
  include EmailHelper

  def ad_user_sync_status(options)
    ActionMailer::Base.set_email_config options[:account].primary_email_config

    attachments["ad_user_sync_status.html"] = {
      mime_type: "text/html",
      content: CloudAdapter::Storage.read(options[:attachment], S3_CONFIG[:itil_bucket])
    } unless options[:attachment].nil?

    @user = options[:user]
    @status = options[:status]
    @probe = options[:probe]
    @account = options[:account]

    headers = mail_headers(options[:account], 'Active Directory users import status Notification', options[:user].email)
    headers.merge!(make_header('Active Directory users import status Notification', options[:account].id))
    mail(headers) do |part|
      part.html { render "ad_user_sync_status", formats: [:html] }
    end
  end

  def crash_report(options)
    ActionMailer::Base.set_email_config options[:account].primary_email_config
    assign_probe_properties(options[:probe])
    attachments['crash_report.json'] = { content: options[:attachment] } if options[:attachment].present?
    headers = mail_headers(options[:account], "Probe #{@probe.name} ran into a problem", options[:probe].report_recipients)
    headers.merge!(make_header('Probe crash report', options[:account].id))
    mail(headers) do |part|
      part.html { render "probe_crash_report", formats: [:html] }
    end
  end

  def sccm_error_report(options)
    ActionMailer::Base.set_email_config options[:account].primary_email_config
    assign_probe_properties(options[:probe])
    @errors = options[:errors]
    headers = mail_headers(options[:account], "Probe #{@probe.name} has one or more invalid configurations", options[:probe].report_recipients)
    headers.merge!(make_header('Probe SCCM error report', options[:account].id))
    mail(headers) do |part|
      part.html { render "sccm_#{options[:error_type]}_error", formats: [:html] }
    end
  end

  def scheduled_report(options)
    ActionMailer::Base.set_email_config options[:account].primary_email_config
    assign_probe_properties(options[:probe])
    add_attachments(attachments, options)
    subject = options[:summary].present? ? "Scan report for Probe #{@probe.name} (#{DateTime.now.strftime( AccountConstants::DATEFORMATS_TYPES[AccountConstants::DATEFORMATS[options[:account].date_format]][:short_account_date]["12h"])})" : "Failed to generate sync report - Unable to communicate with probe #{@probe.name}"
    log_blank_report(options[:account].id) if options[:summary].blank?
    headers = mail_headers(options[:account], subject, options[:to_emails])
    headers.merge!(make_header('Probe scheduled report', options[:account].id, SYSTEM))
    mail(headers) do |part|
      part.html { render "probe_scheduled_report", formats: [:html] }
    end
  end

  def log_blank_report(account_id)
    FsLogger.discovery("id:#{@probe.id}, ver:#{@probe.version}, acc:#{account_id}, type:P, os_type:#{@probe.host_os}, data: 'We are unable to generate the sync report for the probe due to blank Summary' ")
  end

  def inactive_report(options)
    ActionMailer::Base.set_email_config options[:account].primary_email_config
    assign_probe_properties(options[:probe], options[:inactive_days])
    headers = mail_headers(options[:account], "Probe #{@probe.name} has been inactive for more than #{options[:inactive_days]} days", options[:probe].report_recipients)
    headers.merge!(make_header('Probe inactive report', options[:account].id))
    mail(headers) do |part|
      part.html { render "probe_inactive_report", formats: [:html] }
    end
  end

  private

  def mail_headers(account, subject, to_emails)
    {
      subject:                    subject,
      to:                         to_emails,
      from:                       account.default_friendly_email,
      'Reply-to':                 account.default_friendly_email,
      'Auto-Submitted':           'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply',
      sent_on:                    Time.zone.now
    }
  end

  def assign_probe_properties(probe, inactive_days = nil)
    @probe = probe
    @probe_type = @probe.sccm? ? 'SCCM probe' : 'probe'
    @last_refreshed = @probe.last_refreshed.present? ? @probe.last_refreshed.utc.strftime(Account.current.date_type(:short_day_with_time)) + ' UTC' : '--'
    @location_name = @probe.location&.name || '--'
    @ad_user_field_mapping_name = @probe.ad_user_field_mapping&.name || '--'
    @user_name = @probe.user&.name || '--'
    @probe_status = probe_status
    @inactive_days = inactive_days
  end

  def probe_status
    status = Itil::Probe::STATUS.key(@probe.status)
    (status == :crashed || status == :config_error) ? 'Error' : status.to_s.humanize
  end

  def add_attachments(attachments, options)
    @summary = options[:summary]
    @files = options[:files].present?
    options[:files].each do |file_name, content|
      attachments["#{file_name.to_s}.csv"] = { content: content }
    end if @files
  end
end
