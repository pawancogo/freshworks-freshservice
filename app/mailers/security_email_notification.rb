class SecurityEmailNotification < ApplicationMailer

  include EmailHelper

  def agent_alert_mail(model, subject, changed_attributes)
    ActionMailer::Base.set_email_config model.account.primary_email_config

    Time.zone = model.time_zone
    headers = {
      :to    => model.email,
      :from  => Account.current.default_friendly_email,
      :subject => subject,
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    account_id = -1
    account_id = Account.current.id if Account.current
    headers.merge!(make_header("Agent Alert Email", account_id, TRANSACTION))
    @changes = changed_attributes
    @time = Time.zone.now.strftime('%B %e %l:%M %p %Z')
    @model = model

    language = @model&.language || @account.language || I18n.default_locale
    I18n.with_locale(language) do
      mail(headers) do | part|
        part.text { render "agent_alert_mail", formats: [:text] }
        part.html { render "agent_alert_mail", formats: [:html] }
      end
    end
  end

  def agent_mail_api_key_enablement(user, options = {})
    e_notification = Account.current.email_notifications.find_by(notification_type: options[:notification_type])
    return unless e_notification&.agent_notification?
    agent_template = e_notification.get_agent_template(user)
    service_desk_name_data = { recipient: user }
    email_subject = Liquid::TemplateWrapper.parse(agent_template.first).render('service_desk_name_source' => service_desk_name_data)
    email_body = Liquid::TemplateWrapper.parse(agent_template.last).render('agent' => user, 'service_desk_name_source' => service_desk_name_data)
    headers = {
      to: user.email,
      from: Freshservice::Support.email,
      subject: email_subject,
      sent_on: Time.zone.now,
      "Reply-to" => '',
      "Auto-Submitted" => 'auto-generated',
      "X-Auto-Response-Suppress" => 'DR, RN, OOF, AutoReply'
    }
    headers.merge!(make_header('Agent Alert Email', Account.current.id, TRANSACTION))
    mail(headers) do |part|
      part.text do
        @body = Helpdesk::HtmlSanitizer.plain(email_body)
        render "agent_api_key_enablement",
        formats: [:text]
      end
      part.html do
        @body = email_body
        render "agent_api_key_enablement",
        formats: [:html]
      end
    end
  end

  def admin_user_activation_instructions(options)
    @user_details = options
    headers = {
      :to => @user_details[:user_email],
      :from => Freshservice::Support.email,
      :subject => "Activation Instructions for admin",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Admin User Activation", -1, INTERNAL))
    mail(headers) do | part|
      part.html { render "admin_user_activation_instructions", formats: [:html] }
  end
end

  def admin_alert_mail(model, subject, body_message_file, changed_attributes, options = {} )
    options = {} if options.nil?
    @account = Account.current
    Time.zone = @account.time_zone
    headers = {
      :to    => options[:admins]&.map(&:email) || Account.current.notification_emails,
      :from  => Freshservice::Support.email,
      :subject => subject,
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }

    headers.merge!(make_header("Admin Alert Email", @account.id, TRANSACTION))
    @changes = changed_attributes
    @time = Time.zone.now.strftime('%l:%M %p %Z on %B %e')
    @model = model
    @cur_user = options[:cur_user]
    @model_name = options[:model_name] || @model.name if @model.is_a?(User)
    @model_email = options[:model_email] || @model.email if @model.is_a?(User)
    @has_restricted_groups = options[:has_restricted_groups]
    @has_restricted_workspaces = options[:has_restricted_workspaces]
    @enablement_action = options[:enablement_action]
    @time = Time.zone.now.strftime('%B %e, %Y at %l:%M %p %Z') if @enablement_action
    @portal_name = options[:portal_name]
    @portal_url = options[:portal_url]
    @client_name = options[:client_name]
    @create_fs_agent_data = options

    language = options[:language] || options[:admins]&.first&.language || @account.language || I18n.default_locale
    I18n.with_locale(language) do
      mail(headers) do | part|
        part.text { template_name = body_message_file.split('.').first; render template_name, formats: [:text] }
        part.html { template_name = body_message_file.split('.').first; render template_name, formats: [:html] }
      end
    end

  end

  def fs_support_agent_mail(model, subject, options = {})
    ActionMailer::Base.set_email_config model.account.primary_email_config
    Time.zone = model.time_zone
    headers = {
      :to    => model.email,
      :from  => Account.current.default_friendly_email,
      :subject => subject,
      :sent_on => Time.zone.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated",
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Agent Alert Email", Account.current.id, TRANSACTION))
    @time = Time.zone.now.strftime('%B %e %l:%M %p %Z')
    @model = model
    language = @model.language || @account.language || I18n.default_locale
    @create_fs_agent_data = options
    I18n.with_locale(language) do
      mail(headers) do | part|
        part.text { render "agent_notify_add_fs_support_agent", formats: [:text] }
        part.html { render "agent_notify_add_fs_support_agent", formats: [:html] }
      end
    end
  end
end
