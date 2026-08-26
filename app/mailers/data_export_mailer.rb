# frozen_string_literal: true

class DataExportMailer < ApplicationMailer
	
  layout "email_font"

  include Asset::CiTypeToAssetType
  helper Asset::CiTypeToAssetType
  include EmailHelper
  
  def data_backup(options={})
    set_email_config
    headers = {
      :to    => options[:email],
      :from  => (options[:export_params]||{})[:from_email].presence || Account.current.default_friendly_email,
      :subject => "Data Export for #{options[:host]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Data Backup", Account.current.id, TRANSACTION))
    @url = options[:url]
    mail(headers) do | part|
      part.html { render "data_backup", :formats => [:html] }
    end
  end

  def archived_data_backup(options = {})
    set_email_config
    headers = {
      :to    => options[:email],
      :from  => (options[:export_params] || {})[:from_email].presence || Account.current.default_friendly_email,
      :subject => "Archived Data Export for #{options[:host]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated",
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Data Backup", Account.current.id, TRANSACTION))
    @url = options[:url]
    mail(headers) do | part|
      part.html { render "archived_data_backup", formats: [:html] }
    end
  end

  def ticket_export(options={})
    from_email = (options[:export_params] || {})[:from_email].presence || WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
    email_address = Mail::Address.new(from_email).address
    set_email_config(Account.current.email_configs.find_by(reply_email: email_address))
    headers = {
      :subject   => formatted_export_subject(options),
      :to        => options[:user].email,
      :from      => from_email,
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Ticket Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @url  = options[:url]
    @portal_name = options[:portal_name]
    mail(headers) do |part|
      part.html { render "ticket_export", :formats => [:html] }
    end
  end

  def activities_export(options)
    set_email_config
    @user_hash = options
    headers = {
      :subject   => I18n.t('activities_log.export_content_subject', human_display_id: "##{options[:human_display_id]}"),
      :to        => options[:user].email,
      :from      => Account.current.default_friendly_email,
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    #'change' string can be removed after deployment
    headers.merge!(make_header("Activities Export", Account.current.id, TRANSACTION))
    if options[:file_path].present?
      file_name = options[:file_path].split("/").last
      attachments[file_name] = { :content => File.read(options[:file_path], :mode => "rb") }
    end 

    mail(headers) do |part|
      part.html { render "activities_export", :formats => [:html] }
    end
  end

  def project_time_sheets_export(options={}, no_records)
    set_email_config
    subject = no_records ? 'export_data.no_project_time_sheets_export.subject' : 'export_data.project_time_sheets_export.subject'
    headers = {
      :subject   => I18n.t(subject, :title => options[:title], :domain => options[:domain]),
      :to        => options[:user].email,
      :from      => Account.current.default_friendly_email,
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Project Time Sheets Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @portal_name = options[:portal_name]
    @url  = options[:url]
    @message = no_records ? I18n.t('export_data.no_project_time_sheets_export.body') : I18n.t('export_data.project_time_sheets_export.body', @url)
    @no_records = no_records
    mail(headers) do |part|
      part.html { render "project_time_sheets_export", :formats => [:html] }
    end
  end

  def data_export(options={})
    set_email_config(options[:workspace].primary_email_config)
    headers = {
      :subject                        => get_mail_subject(options, :success),
      :to                             => options[:user][:email],
      :from                           => (options[:export_params]||{})[:from_email].presence || Account.current.default_friendly_email,
      :date                           => Time.now,
      "Reply-to"                      => "", 
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Data Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @url = options[:url]
    @export_type = options[:export_type]
    
    mail(headers) do |part|
      # part.text { render "data_export.plain" }
      part.html { render "data_export", formats: [:html] }
    end
  end

  def audit_log_export(options={})
    set_email_config
    @export_details = {}
    @export_details[:user] = options[:user]
    @export_details[:portal] = options[:portal]

    file_present = options[:file_path].present?
    
    headers = {
      :subject   => options[:status] ? (file_present ? "Export of Audit Log is complete" : "No data for export of Audit Logs") : "Export of Audit Log failed",
      :to        => @export_details[:user].email,
      :from      => Account.current.default_friendly_email,
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Audit Log Export", Account.current.id, TRANSACTION))
    if file_present && options[:status]
      file_name = options[:file_path].split("/").last
      attachments[file_name] = { :content => File.read(options[:file_path], :mode => "rb") }
      @export_details[:content] = "The audit logs for your service desk is ready. You can access it by downloading the attached CSV file."
    else
      @export_details[:content] = "The audit logs export failed. Please try again" unless options[:status]
      @export_details[:content] = "There is no data for the applied filters" unless file_present
    end

    mail(headers) do |part|
      part.html { render "audit_log_export", formats: [:html] }
    end
  end

  def no_export_data(options={})
    set_email_config
    headers = {
      :subject                        => get_mail_subject(options, :failure),
      :to                             => options[:user][:email],
      :from                           => (options[:export_params]||{})[:from_email].presence || Account.current.default_friendly_email,
      :date                           => Time.now,
      "Reply-to"                      => "", 
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("No Export Data", Account.current.id, TRANSACTION))
    @user = options[:user]
    @export_type = options[:export_type]
    
    mail(headers) do |part|
      # part.text { render "no_export_data.plain" }
      part.html { render "no_export_data", formats: [:html] }
    end
  end

  def data_export_failure(options = {})
    set_email_config
    headers = {
      subject: options[:subject] || "Data Export Failed for Account id: #{Account.current.id}.\nPod details: #{PodConfig['CURRENT_POD']}",
      from: options[:from] || Account.current.default_friendly_email,
      cc: '',
      bcc: options[:bcc],
      to: options[:to]
    }
    headers.merge!(make_header("Data Export Failure", Account.current.id, TRANSACTION))
    @content = options[:content]

    mail(headers) do |part|
      part.html { render "data_export_failure", formats: [:html] }
    end
  end

  def no_tickets(options={})
    set_email_config
    headers = {
      :subject  => I18n.t('export_data.no_tickets_in_range', domain: options[:domain]),
      :to       => options[:user][:email],
      :from     => (options[:export_params] || {})[:from_email].presence || WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email'),
      :sent_on  => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("No tickets", Account.current.id, TRANSACTION))
    @user = options[:user]
    @portal_name = options[:portal_name]
    mail(headers) do |part|
      part.html { render "no_tickets", :formats => [:html] }
    end
  end

  def customer_export(options={})
    set_email_config
    options[:type] = Account.current.features_included?(:msp_plugin) ? I18n.t('search.requesters_msp') : I18n.t('search.requesters')
    headers = {
      :subject                        => CustomTranslate.by_strategy('export_data.customer_export.subject', type: options[:type].capitalize, domain: options[:domain]),
      :to                             => options[:user].email,
      :from                           => (options[:export_params] || {})[:from_email].presence || WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email'),
      :date                           => Time.now,
      "Reply-to"                      => "", 
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Customer Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @url = options[:url]
    @field = options[:type]
    
    mail(headers) do |part|
      # part.text { render "customer_export.plain" }
      part.html { render "customer_export", formats: [:html] }
    end
  end

  def workspace_export(options = {})
    set_email_config
    options[:type] = WorkspaceService::Manager.get_service.label
    headers = {
      :subject                        => CustomTranslate.by_strategy('export_data.workspace_export.subject', type: options[:type].capitalize),
      :to                             => options[:user].email,
      :from                           => (options[:export_params] || {})[:from_email].presence || WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email'),
      :date                           => Time.zone.now,
      "Reply-to"                      => "",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("#{WorkspaceService::Manager.get_service.label} Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @url = options[:url]
    @field = options[:type]

    mail(headers) do |part|
      part.html { render "workspace_export", formats: [:html] }
    end
  end

  def location_export(options = {})
    set_email_config
    headers = {
      :subject                        => CustomTranslate.by_strategy('export_data.location_export.subject', type: options[:type].capitalize, domain: options[:domain]),
      :to                             => options[:user].email,
      :from                           => (options[:export_params] || {})[:from_email].presence || WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email'),
      :date                           => Time.zone.now,
      "Reply-to"                      => "",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Location Export", Account.current.id, TRANSACTION))
    @user = options[:user]
    @url = options[:url]
    @field = options[:type]

    mail(headers) do |part|
      part.html { render "location_export", formats: [:html] }
    end
  end

  def attachment_url_validation_report(options = {})
    # set_email_config # Since no account is used
    headers = {
      subject: 'Attachment URLs validation report',
      to: options[:email],
      from: Helpdesk::EMAIL[:from],
      date: Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated",
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Validation Report", -1, TRANSACTION))
    @user = options[:name]&.capitalize

    if options[:file_path].present?
      file_name = options[:file_path].split("/").last
      attachments[file_name] = { content: File.read(options[:file_path], mode: 'rb') }
    end

    mail(headers) do |part|
      part.html { render "attachment_url_validation_report", formats: [:html] }
    end
  end

  def agent_export(options = {})
    subject = WorkspaceStrategies::Helpers::Agent.fetch('agent_export_subject', options)
    data_export_config(subject, User::AGENT_EXPORT_TYPE, 'agent_export', options)
  end

  def department_export(options = {})
    data_export_config("#{CustomTranslate.by_strategy('export_data.department_export.subject', msp_dept_title: options[:msp_dept_title].capitalize, domain: options[:domain])}", "Department Export", 'department_export', options)
  end

  def pir_export(options = {})
    set_email_config
    @user = options[:user]
    @url = options[:url]
    @export_type = options[:export_type]
    @pir = options[:pir]
    headers = build_common_email_headers(options, 'Data Export')
    mail(headers) { |part| part.html { render 'pir_export', formats: [:html] } }
  end

  def pir_template_export(options = {})
    set_email_config
    @user = options[:user]
    @url = options[:url]
    @export_type = options[:export_type]
    @template = options[:template]
    headers = build_common_email_headers(options, 'Data Export')
    mail(headers) { |part| part.html { render 'pir_template_export', formats: [:html] } }
  end

  def document_bulk_download_success(options = {})
    set_email_config
    from_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
    headers = {
      subject: I18n.t('itil.requested_document.bulk_download.success_subject'),
      to: options[:user].email,
      from: from_email,
      sent_on: Time.zone.now,
      'Reply-to': from_email,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }
    headers.merge!(make_header('Document Bulk Download', Account.current.id, TRANSACTION))
    @user = options[:user]
    @url = options[:url]
    @document_count = options[:document_count]
    mail(headers) do |part|
      part.html { render 'document_bulk_download_success', formats: [:html] }
    end
  end

  def document_bulk_download_failure(options = {})
    set_email_config
    from_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
    headers = {
      subject: I18n.t('itil.requested_document.bulk_download.failure_subject'),
      to: options[:user].email,
      from: from_email,
      sent_on: Time.zone.now,
      'Reply-to': from_email,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }
    headers.merge!(make_header('Document Bulk Download', Account.current.id, TRANSACTION))
    @user = options[:user]
    mail(headers) do |part|
      part.html { render 'document_bulk_download_failure', formats: [:html] }
    end
  end

  private

  def build_common_email_headers(options, subject_prefix)
    default_from_email = (options.dig(:export_params, :from_email) || {}).presence || Account.current.default_friendly_email
    {
      to: options[:user][:email],
      from: default_from_email,
      subject: get_mail_subject(options, :success),
      date: Time.zone.now,
      'Reply-to': reply_to_email(options),
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge(make_header(subject_prefix, Account.current.id, TRANSACTION))
  end

    def reply_to_email(options)
      if options[:template]
        options[:template].workspace.primary_email_config.random_noreply_email
      else
        options[:pir].ticket.reply_email_config.random_noreply_email
      end
    end

    def data_export_config(sub, type, render_file_name, options = {})
      set_email_config
      headers = {
        subject: sub,
        to: options[:user].email,
        sent_on: Time.now
      }
      from_email = ""
      if type == User::AGENT_EXPORT_TYPE
        from_email = WorkspaceStrategies::Helpers::Agent.fetch('from_email_for_agent_export')
      else
        from_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
      end
      headers[:from] = from_email
      headers.merge!(make_header(type, Account.current.id, TRANSACTION))
      @user = options[:user]
      @url = options[:url]
      @msp_dept_title = options[:msp_title]
      @portal_name = options[:client]&.portal&.name
      mail(headers) do |part|
        part.html { render render_file_name, formats: [:html] }
      end
    end

    def formatted_export_subject(options)
      filter = I18n.t("export_data.#{options[:export_params][:ticket_state_filter]}")
      return I18n.t('export_data.ticket_export.data_migration_export',
                    user: options[:user].name,
              ) if options[:workspace_migration]
      return format_archived_export_subject(options, filter) if options[:export_params][:is_archived]
      I18n.t('export_data.ticket_export.subject',
                       filter: filter,
                       start_date: in_account_format(options[:export_params][:start_date]),
                       end_date: in_account_format(options[:export_params][:end_date]),
                       domain: options[:domain])
    end

    def format_archived_export_subject(options, filter)
      I18n.t('export_data.archive_ticket_export.subject',
             filter: filter,
             start_date: in_account_format(options[:export_params][:start_date]),
             end_date: in_account_format(options[:export_params][:end_date]),
             domain: options[:domain])
    end

    # FS changes - date in account format
    def in_account_format(date)
      date.to_date.strftime(Account.current.date_type(:short_day_separated))
    end

    def get_mail_subject(options, mail_type)
      case options[:export_type]
      when "ci"
        fragment = (is_assets_enabled? ? "Assets": "CIs")
      when "purchase_order"
        fragment = "Purchase Order"
      when "contract"
        fragment = options[:export_type].camelize.pluralize
      when "asset_installation"
        fragment = "Device software"
      when "application"
        fragment = "Software"
      when "application_user", "application_installation"
        fragment = options[:export_type].gsub("application", "software").humanize.pluralize
      when "product"
        fragment = "Products"
      when "business_object_record"
        fragment = "Custom Object"
      when "vendor"
        fragment = "Vendors"
      when "cab"
        fragment = "CAB"
      when "oncall"
        mail_type = :success
        fragment = "on-call schedules from #{in_account_format(options[:start_date])} to #{in_account_format(options[:end_date])}"
      when 'pir'
        fragment = I18n.t('export_data.pir_export.subject', pir_display_id: "#PIR-#{options.dig(:export_params, :export_object_id)}")
      when 'pir_template'
        fragment = I18n.t('export_data.pir_template_export.subject', template_name: options[:template][:name])
      else
        filter = "#{(options.dig(:export_params, :state_filter) ? I18n.t("export_data.#{options[:export_params][:state_filter]}") : "created")} between"
        fragment = "#{options[:export_type].camelize.pluralize}#{((mail_type == :success) ? " #{filter} " : " in range ")}( #{in_account_format(options[:start_date])} to #{in_account_format(options[:end_date])} )"
      end
      domain_name = " for #{options[:domain]}" unless options[:export_type].eql?('pir')
      "#{(mail_type == :success) ? "Export of " : "No "}#{fragment}#{domain_name.presence || ''}"
    end
end
