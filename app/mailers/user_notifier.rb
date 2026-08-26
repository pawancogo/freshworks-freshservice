class UserNotifier < ApplicationMailer

  layout "email_font"

  include EmailHelper
  include MspContentChange
  include Helpdesk::Utils::LocaleMethods

  helper EmailHelper
  helper_method :assignment_data

  MAIL_TYPES.each do |type, header_val|
   define_method "#{type}" do |user_or_email,params,reply_email_config,mail_type = header_val|
      ActionMailer::Base.set_email_config reply_email_config
      send_the_mail(user_or_email, params[:subject], params[:email_body], params[:reply_email], mail_type)
    end
  end
  
  def admin_activation(admin)
    headers = {
      from: Freshservice::Support.email,
      to: admin.email,
      subject: "#{Freshservice::Support.support_name} Account Activation",
      sent_on: Time.zone.now
    }
    headers.merge!(make_header("Admin Activation", admin.account.id))
    @admin          = admin
    @activation_url = register_url( 
      :activation_code => admin.perishable_token, 
      :host => admin.account.host , 
      :protocol => admin.url_protocol 
    )
    @account = admin.account

    mail(headers) do |part|
      part.text { render "admin_activation", formats: [:text] }
      part.html { render "admin_activation", formats: [:html] }
    end

  end
  alias :account_admin_activation :admin_activation 

  def account_activation(user, activation_url)
    account = user.account
    headers = {
      :from                       => account.default_friendly_email,
      :to                         => user.email,
      :subject                    => "Start your #{account.plan_product_display_name} trial: Activate your account",
      :sent_on                    => Time.zone.now,
      :reply_to                   => account.default_friendly_email,
      AUTO_SUBMITTED              => AUTO_GENERATED,
      AUTO_RESPONSE_SUPPRESS      => AUTO_REPLY
    }
    headers.merge!(make_header("Account Activation", account.id))
    @user_details = user
    @activation_url = activation_url
    @account = account
    mail(headers) do |part|
      part.html { render 'account_activation', formats: [:html] }
    end
  end

  def custom_ssl_activation(account, portal_url, elb_name)
    headers = {
      from: Freshservice::Support.email,
      to: account.admin_email,
      subject: 'Custom SSL Activated',
      sent_on: Time.zone.now
    }

    headers.merge!(make_header("Custom SSL Activation", account.id))
    @admin_name   = "#{account.admin_first_name} #{account.admin_last_name}"
    @portal_url   = portal_url
    @elb_name     = elb_name
    @account      = account

    mail(headers) do |part|
      part.text { render "custom_ssl_activation", formats: [:text] }
      part.html { render "custom_ssl_activation", formats: [:html] }
    end
  end

  def custom_ssl_status(account, user, portal_url, status)
    headers = {
      from:        Freshservice::Support.email,
      to:          account.admin_email,
      subject:     I18n.t("account.custom_ssl.mail.subject.#{status}"),
      sent_on:     Time.now
    }

    headers.merge!(make_header("Custom SSL Activation", account.id))
    @user = user
    @portal_url   = portal_url
    @account      = account
    @status       = status

    mail(headers) do |part|
      part.html { render "custom_ssl_status", formats: [:html] }
    end
  end

  def notify_customers_import(options={})
    set_email_config
    options[:type] = Account.current.features_included?(:msp_plugin) ? 'contacts' : 'requesters'

    headers = {
      :subject                    => "Report - Import #{options[:type].capitalize} - #{options[:user].account.host}",
      :to                         => options[:user].email,
      :from                       => options[:user].account.default_friendly_email,
      :sent_on                    => Time.now,
      :"Reply-to"                 => "#{options[:user].account.default_friendly_email}", 
      :"Auto-Submitted"           => "auto-generated", 
      :"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }

    headers.merge!(make_header("Notify Customers Import", options[:user].account.id))
    @user = options[:user]
    @type = options[:type]
    @file_name = options[:imported_file_name]
    @total = options[:total]
    @created = options[:created_count]
    @updated = options[:updated_count]
    @failed = options[:failed_count]
    @attachment = options[:file_name]
    @import_success = options[:import_success]
    @corrupted = options[:corrupted]
    @wrong_csv = options[:wrong_csv]

    unless options[:file_path].nil?
      attachments[options[:file_name]] = {
        :mime_type => "text/csv",
        :content => File.read(options[:file_path], :mode => "rb")
      }
    end

    mail(headers) do |part|
      part.text { render "notify_customers_import", formats: [:text] }
      part.html { render "notify_customers_import", formats: [:html] }
    end 
  end

  def notify_agents_import(options={})
    set_email_config
    user_account = options[:user].account
    headers = {
      subject: I18n.t('agent_import.mailer.subject', account_full_domain: user_account.host),
      to: options[:user].email,
      from: user_account.default_friendly_email,
      sent_on: Time.now,
      "Reply-to": "#{user_account.default_friendly_email}", 
      "Auto-Submitted": "auto-generated", 
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }

    headers.merge!(make_header("Notify Agents Import", user_account.id))

    @mailer_options = options
    @msp_enabled = user_account.features_included?(:msp_plugin)

    unless options[:file_path].nil?
      attachments[options[:file_name]] = {
        :mime_type => "text/csv",
        :content => File.read(options[:file_path], :mode => "rb")
      }
    end

    mail(headers) do |part|
      part.text { render "notify_agents_import", formats: [:text] }
      part.html { render "notify_agents_import", formats: [:html] }
    end 
  end

  def notify_webhook_failure(account, to_email, triggering_rule, url)
    Time.zone = account.time_zone
    headers = {
      subject: "Please recheck the webhook settings in your account",
      to: to_email,
      from: Freshservice::Support.email,
      sent_on: Time.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    
    headers.merge!(make_header(nil, nil, account.id, "Notify Webhook Failure"))
    @automation_name = triggering_rule[:name]
    @automation_link = triggering_rule[:link]
    @webhook_url = url
    
    mail(headers) do |part|
      part.html { render "webhook_failure", formats: [:html] }
    end
  end

  def servicedesk_url_reminder(email_id, servicedesk_urls)
    headers = {
      subject: 'Your Freshservice Portal Information',
      to: email_id,
      from: Freshservice::Support.email,
      sent_on: Time.zone.now
    }
    account_id = -1
    account_id = Account.current.id if Account.current
    headers.merge!(make_header("Servicedesk Url Reminder", account_id))
    @servicedesk_urls = servicedesk_urls
    @user_email = email_id
    mail(headers) do |part|
      part.html { render "servicedesk_url_reminder", :formats => [:html] }
    end   
  end

  def one_time_password(email_id,text = "")
    headers = {
      subject: "One time password instructions to login",
      to: email_id,
      from: Helpdesk::EMAIL[:requester_from_address],
      sent_on: Time.now,
      body: text
    }
    headers.merge!(make_header("Admin OTP Login", -1, INTERNAL))
    mail(headers)
  end

  def failure_transaction_notifier(email_id, content = "")
      headers = {
      :subject    => "Payment failed for auto recharge of day passes",
      :to         => email_id,
      :from       => AppConfig["billing_email"],
      :sent_on    => Time.now
    }
    @content = content
    mail(headers) do |part|
      part.text { render "failure_transaction_notifier", formats: [:text] }
      part.html { render "failure_transaction_notifier", formats: [:html] }
    end
  end

  def notify_business_object_import(options = {})
    ws = options[:workspace].presence ||
      Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]
    ws_mail_config = ws.primary_email_config

    set_email_config(ws_mail_config)

    user_account = options[:user].account
    headers = {
      subject: I18n.t('admin.business_object.import.subject', business_object_title: options[:business_object], account_full_domain: user_account.host),
      to: options[:user].email,
      from: ws_mail_config.friendly_email,
      sent_on: Time.now,
      "Reply-to": "#{user_account.default_friendly_email}",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Notify Business Object Import", user_account.id))

    @bo_email_params = options
    if options[:failed_count] > 0 && options[:file_path].present?
      attachments[options[:file_name]] = {
        mime_type: "text/csv",
        content: File.read(options[:file_path], mode: "rb")
      }
    end

    mail(headers) do |part|
      part.text { render "notify_business_object_import", formats: [:text] }
      part.html { render "notify_business_object_import", formats: [:html] }
    end
  end

  def trans_threshold_notifier_localized(account, usage_per, title, options = {})
    Time.zone = account.time_zone
    headers = {
      to: options[:to_emails],
      from: Freshservice::Support.email,
      sent_on: Time.zone.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    if options[:module].to_sym == :webrequest
      headers["Message-ID"] = SecureRandom.uuid
      headers["X-Entity-Ref-ID"] = SecureRandom.uuid
    end
    @content = {usage_per: usage_per, title: title, link: account.subscription_url, portal_url: account.full_domain_url}
    I18n.with_locale(options[:language] || I18n.default_locale) do
      headers[:subject] = (usage_per == 100) ? I18n.t("mailer_notifier.#{options[:module]}_threshold_notifier.limit_exhausted.subject") : I18n.t("mailer_notifier.#{options[:module]}_threshold_notifier.#{usage_per}%_consumed.subject", percentage: usage_per)
      mail(headers) do |part|
        part.text { render "trans_threshold_notifier_#{options[:module]}_localized", formats: [:text] }
        part.html { render "trans_threshold_notifier_#{options[:module]}_localized", formats: [:html] }
      end
    end
  end

  def subflow_publish_notifier(account, options = {})
    Time.zone = account.time_zone
    headers = {
      to: options[:to_email],
      from: AppConfig['from_email'],
      sent_on: Time.zone.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply",
      "Message-ID": SecureRandom.uuid,
      "X-Entity-Ref-ID": SecureRandom.uuid,
    }
    @content = {failed_workflows: options[:failed_workflows], published_workflows: options[:published_workflows], subflow_name: options[:subflow_name]}
    I18n.with_locale(options[:language] || I18n.default_locale) do
      headers[:subject] = I18n.t("mailer_notifier.subflow_publish_notifier.subject", subflow_name: options[:subflow_name])
      mail(headers) do |part|
        part.text { render "subflow_publish_notifier", formats: [:text] }
        part.html { render "subflow_publish_notifier", formats: [:html] }
      end
    end
  end

  def trans_esign_usage_notifier(account, usage_per, mod, options = {})
    Time.zone = account.time_zone
    headers = {
      to: options[:to_emails],
      from: Freshservice::Support.email,
      sent_on: Time.zone.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    @content = {usage_per: usage_per, link: account.subscription_url}
    I18n.with_locale(options[:language] || I18n.default_locale) do
      headers[:subject] = (usage_per == 100) ? I18n.t('js_translations.document_template.e_signature_transcation_mail.esign_usage_full_limit_exhasted_subject') : I18n.t('js_translations.document_template.e_signature_transcation_mail.esign_usage_limit_alert_subject')
      mail(headers) do |part|
        part.text { render "trans_threshold_esign_usage_notifier", formats: [:text] }
        part.html { render "trans_threshold_esign_usage_notifier", formats: [:html] }
      end
    end
  end

  def send_support_email_selfserv(account, user, sso_type)
    headers = { from: AppConfig['self_serv_support_email']['from_email'], to: AppConfig['self_serv_support_email'][Rails.env],
        subject: "#{Freshservice::Support.support_name} Feedback: Help with migration to Freshworks authentication mechanism",
        sent_on: Time.zone.now
    }
    headers.merge!(make_header('Help with migration', account.id))
    @migration_details = { admin_name: user.name, admin_email: user.email, acc_id: account.id, acc_url: account.full_domain,
                          org_name: account.organisation.name, org_url: account.organisation_domain, sso_type: sso_type }
    response = mail(headers) do |part|
      part.text { render "selfserv_support", formats: [:text] }
      part.html { render "selfserv_support", formats: [:html] }
    end
    Rails.logger.info "sending mail to create ticket in support.freshservice.com #{response.inspect}"
    response
  end

  def notify_group_membership_changes(options = {})
    user_account = options[:user].account
    options[:agent_type] = options[:agent_type] ? 'observer' : 'member'
    base_key = if options[:leader]
                 agent_type = options[:agent_type]
                 'group_leader'
               else
                 agent_type = options[:agent_type].capitalize
                 'member'
               end
    options[:key] = "#{base_key}_#{options[:action]}"

    headers = {
      to: options[:to_emails],
      from: Freshservice::Support.email,
      sent_on: Time.now,
      "Reply-to": "#{user_account.default_friendly_email}",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("#{base_key.titleize} Change Alert Email", Account.current.id, TRANSACTION))
    @changes = options
    @time = Time.zone.now.strftime('%B %e %l:%M %p %Z')
    @model = options[:model]
    I18n.with_locale(options[:language] || I18n.default_locale) do
      headers[:subject] = I18n.t("mailer_notifier.security_notification.#{options[:key]}_subject", agent_type: agent_type, account_name: user_account.name)
      mail(headers) do |part|
        part.text { render 'group_membership_changed', formats: [:text] }
        part.html { render 'group_membership_changed', formats: [:html] }
      end
    end
  end

  def notify_departments_import(options = {})
    set_email_config
    user_account = options[:user].account
    headers = {
      subject: I18n.t(options[:msp_enabled] ? 'department_import.mailer.subject_msp' : 'department_import.mailer.subject', account_full_domain: user_account.host),
      to: options[:user].email,
      from: user_account.default_friendly_email,
      sent_on: Time.zone.now,
      "Reply-to": "#{user_account.default_friendly_email}",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }

    headers.merge!(make_header("Notify Departments Import", user_account.id))
    options[:type] = I18n.t(msp_content('department_import.dept_title'))

    @mailer_options = options

    unless options[:file_path].nil?
      attachments[options[:file_name]] = {
        mime_type: "text/csv",
        content: File.read(options[:file_path], mode: "rb")
      }
    end

    mail(headers) do |part|
      part.text { render "notify_departments_import", formats: [:text] }
      part.html { render "notify_departments_import", formats: [:html] }
    end
  end

  def notify_import(options = {})
    set_email_config
    default_friendly_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
    user_account = options[:user].account
    subject = (options[:failed_count] > 0) ? 'imports.mailer.subject_client_errors' : 'imports.mailer.subject_client_success'
    options[:singular_type] = I18n.t("flash.import.module_names.#{options[:type].singularize}")
    options[:plural_type] = I18n.t("flash.import.module_names.#{options[:type].pluralize}")
    headers = {
      subject: I18n.t(subject, type: options[:plural_type]),
      to: options[:user].email,
      from: default_friendly_email,
      sent_on: Time.zone.now,
      "Reply-to": "#{default_friendly_email}",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }

    headers.merge!(make_header("Notify Import", user_account.id))

    @mailer_options = options

    unless options[:file_path].nil?
      attachments[options[:file_name]] = {
        mime_type: "text/csv",
        content: File.read(options[:file_path], mode: "rb")
      }
    end

    mail(headers) do |part|
      part.text { render "notify_import", formats: [:text] }
      part.html { render "notify_import", formats: [:html] }
    end
  end

  def notify_auto_recharge(options, recharge_successful)
    headers = {
      from: Freshservice::Support.email,
      sent_on: Time.zone.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated",
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    name = Account.current.users.find_by(email: Account.current.invoice_emails.first)&.first_name

    recharge_mail_content(recharge_successful, options, name)

    Account.current.users.where(email: Account.current.invoice_emails).select(:id, :email, :language).group_by(&:language).each do |language, users|
      I18n.locale = language || Account.current.language
      headers[:to] = users.map { |x| x.emails }
      headers[:subject] = recharge_successful ? I18n.t('js_translations.connector_apps_messages.auto_recharge.recharge_success_subject') : I18n.t('js_translations.connector_apps_messages.auto_recharge.recharge_failure_subject')
      @content[:error_msg] = "#{I18n.t('js_translations.connector_apps_messages.auto_recharge.failure.due_to')} " + @content[:error_msg] if @content[:error_msg].present?
      mail(headers) do |part|
        part.text { render "conn_apps_auto_recharge_notifier", formats: [:text] }
        part.html { render "conn_apps_auto_recharge_notifier", formats: [:html] }
      end
    end
  end

  def recharge_mail_content(recharge_successful, options, name)
    if recharge_successful
      @content = { name: name, tasks: options[:recharge_quantity] * Workato::Constants::ADDON_BASE_COUNT[:non_recurring], recharge_successful: recharge_successful }
    else
      @content = { name: name, tasks: options[:tasks_remaining], recharge_successful: recharge_successful, error_msg: options[:error_msg], account_url: "https://#{Account.current.full_domain}", subscription_url: Account.current.manage_subscription_url }
    end
  end

  def copilot_access_granted(agent)
    account = agent.account
    return unless account

    # Set Account.current for callbacks and email delivery
    account.make_current
    ActsAsTenant.current_tenant = account
    set_user_locale(agent.user)

    @agent_name = agent.name
    @dashboard_url = account.full_domain

    mail(copilot_access_granted_headers(account, agent)) do |part|
      part.html { render 'copilot_access_granted', formats: [:html] }
    end
  rescue => e
    Rails.logger.error "[UserNotifier] Error sending copilot access granted email for agent #{agent&.id}: #{e.message}"
    raise
  end

  def portal_user_mapping_success(account, admin, portal, options = {})
    return unless account && admin&.email && portal

    account.make_current
    ActsAsTenant.current_tenant = account
    set_user_locale(admin)

    @admin = admin
    @portal_name = portal.name
    @portal_url = portal.full_url

    mail(portal_user_mapping_success_headers(account, admin)) do |part|
      part.html { render 'portal_user_mapping_success', formats: [:html] }
    end
  rescue => e
    Rails.logger.error "[UserNotifier] Error sending portal user mapping success email for user #{admin.id}: #{e.message}"
    raise
  end

  def copilot_license_assignment_summary(account, admin_email, options = {})
    return unless account && admin_email

    # Ensure Account.current is set for EmailDelivery worker context
    account.make_current
    ActsAsTenant.current_tenant = account
    @options = options

    admin_user = account.users.find_by(email: admin_email)
    @admin_first_name = admin_user&.first_name || admin_email.split('@').first
    @dashboard_url = "#{account.full_domain_url}#{Ember::PathConstants::DASHBOARD_PATH}?#{Ember::PathConstants::DASHBOARD_OPEN_MODAL_QUERY}&#{Ember::PathConstants::DASHBOARD_REASSIGN_QUERY}"
    set_user_locale(admin_user)

    template_name = copilot_assignment_template_name(assignment_data[:success], assignment_data[:failure])

    mail(headers(account: account, admin_email: admin_email, subject: copilot_assignment_subject(assignment_data))) do |part|
      part.html { render template_name, formats: [:html] }
    end
  rescue => e
    Rails.logger.error "[UserNotifier] Error in copilot_license_assignment_summary - account_id: #{account&.id}, error: #{e.message}"
    raise
  end

  def sharepoint_log_export(options = {})
    I18n.with_locale(options[:language] || I18n.default_locale) do
    @sync_start_time = options[:sync_start_time]
    response =  mail( sharepoint_log_export_mail_headers(options) ) do |part|
      part.html { render "sharepoint_export_#{options[:status]}_notifier" }
    end
    Rails.logger.info "log export report sent on email #{response.inspect}"
    response
    end
  end

  private

  def portal_user_mapping_success_headers(account, admin)
    {
      from: account.default_friendly_email,
      to: admin.email,
      subject: I18n.t('mailer_notifier.portal_user_mapping_success.subject'),
      sent_on: Time.zone.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge!(make_header('Portal User Mapping Success', account.id))
  end

  def copilot_access_granted_headers(account, agent)
    {
      from: account.default_friendly_email,
      to: agent.email,
      subject: I18n.t('mailer_notifier.copilot_access_granted.subject'),
      sent_on: Time.zone.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge!(make_header("Copilot Access Granted", account.id))
  end

  def copilot_assignment_template_name(success, failure)
    return 'copilot_license_assignment_all_success' if failure.zero?
    return 'copilot_license_assignment_all_fail' if success.zero?
    'copilot_license_assignment_partial_success'
  end

  def copilot_assignment_subject(assignment_data)
    return I18n.t("copilot.all_success_subject", total: assignment_data[:total]) if assignment_data[:failure].zero?
    return I18n.t("copilot.all_failed_subject") if assignment_data[:success].zero?
    I18n.t("copilot.partial_success_subject", success: assignment_data[:success], total: assignment_data[:total])
  end

  def headers(account:, admin_email:, subject:)
    {
      from: account.default_friendly_email,
      to: admin_email,
      subject: subject,
      sent_on: Time.zone.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge!(make_header("Copilot License Assignment Summary", account.id))
  end

  def assignment_data
    @assignment_data ||= copilot_assignment_data(@options)
  end

  def copilot_assignment_data(options)
    stats = options[:stats] || options
    success = stats[:success] || 0
    failure = stats[:failure] || 0
    total = stats[:total] || (success + failure)
    { success: success, failure: failure, total: total }
  end

  def sharepoint_log_export_mail_headers(options)
    user = Account.current.users.find_by(id: options[:user_id])
    @first_name = user.first_name
    headers = {
      from: Freshservice::Support.email,
      sent_on: Time.zone.now,
      'Reply-to': '',
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }
    attachments[options[:filename]] = {
      mime_type: 'text/csv',
      content: options[:csv_content]
    } if options[:csv_content].present?
    headers[:to] = user.emails
    headers[:subject] = I18n.t("sharepoint.export_email.subject.#{options[:status]}", sync_start_time: @sync_start_time )
    headers
  end

    def send_the_mail(user_or_email, subject, email_body, reply_email =nil, type)
      headers = {
        :to => user_or_email.email, 
        :from => reply_email || user_or_email.account.default_friendly_email,
        :subject => subject,
        :sent_on => Time.zone.now,
        :reply_to => "#{reply_email || user_or_email.account.default_friendly_email}",
        :"Auto-Submitted" => "auto-generated", 
        :"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
        }
      headers.merge!(make_header(type, user_or_email.account.id))
      mail(headers) do |part|
          part.text do
            @body = Helpdesk::HtmlSanitizer.plain(email_body)
            render "user_notification_mail", formats: [:text]
          end

          part.html do
            @body = email_body
            @account = user_or_email.account
            render "user_notification_mail", formats: [:html]
          end
      end
    end
end
