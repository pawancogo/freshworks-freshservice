# encoding: utf-8
class Itil::Notifier < ApplicationMailer

  include Helpdesk::NotifierFormattingMethods
  include Helpdesk::TicketNotifierHelper
  include Subscription::Currencies::Constants
  include Freshrelease::FreshreleaseUtil
  include Helpdesk::Utils::LocaleMethods
  include Va::EmailHelperMethods
  include Helpdesk::PrivateInlineAttachments
  include Workflow::FunctionalDataUtil
  include ::Journeys::Util
  include EmailFailureConstants
  extend ParserUtil

  layout "email_font"
  include EmailHelper

  APPROVAL_TEMPLATE_DATA = {
    'cab_selected_members' => 'cab_selected_members',
    'last_approver' => 'last_approver_id',
    'approval.comments' => 'matching_approvals',
    'nth_level_approval_status' => 'nth_level_approval_status',
    'final_approval' => 'final_approval' ,
  }.freeze

  def self.send_journey_notification(notification_type, mod, user_key = :owner, permission_check = :agent_notification?, options = {})
    mod = Journey.new(mod) unless mod.is_a?(ActiveRecord::Base) # While enqueing job by passing object as param internally record is being fetched by ID which results in data loss for psedo model
    Rails.logger.info "Sending Notification for Type :: #{::Journeys::Util.notification_to_event_mapping[notification_type]}"
    return notify_module_assigned_to_group(notification_type, mod, nil, nil, true) if Itil::EmailNotificationConstants::JOURNEY_GROUP_NOTIFICATIONS.include?(notification_type)
    notification = get_notification(mod, notification_type, true)
    return unless notification&.public_send(permission_check) && mod.respond_to?(user_key)

    user = mod.public_send(user_key)
    return unless user

    recipients = build_recipients(mod, user, user_key, options)
    return if recipients.blank?

    Task::Service::JourneyTaskableLoader.call(mod) if mod.is_a?(Itil::ItTask)
    template_metadata =
      if Account.current.multiple_portals_itsm_enabled?
        WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
          'resolve_template_metadata',
          user,
          workspace: get_template_workspace(mod),
          resolution_type: resolved_recipient_type(notification_type, user, permission_check),
          requester: notification_requester(mod),
        )
      else
        {}
      end
    email_body = construct_email_body(mod).merge(
      'service_desk_name_source' => { entity: mod, recipient: user }
    )
    apply_resolved_portal_service_desk_name!(email_body, template_metadata)
    subject, content = permission_check.eql?(:agent_notification?) ? get_template(notification, user) : get_requester_template(notification, user)
    email_notification(
      from: get_task_email_config(mod),
      mod: mod,
      recipients: recipients,
      email_body: content.render(email_body, **template_metadata).html_safe,
      subject: subject.render(email_body, **template_metadata).html_safe
    ).deliver_custom and return
  end

  def self.resolved_recipient_type(notification_type, recipient_user, permission_check = :agent_notification?)
    if Itil::EmailNotificationConstants::JOURNEY_INITIATOR_NOTIFICATIONS.include?(notification_type)
      return :agent if permission_check.eql?(:agent_notification?)
      return :requester
    end
    return :agent if Itil::EmailNotificationConstants::JOURNEY_AGENT_RECIPIENT_NOTIFICATIONS.include?(notification_type)

    return :task_fulfiller if Itil::EmailNotificationConstants::JOURNEY_STAKEHOLDER_NOTIFICATIONS.include?(notification_type)
  end

  def self.build_recipients(mod, user, user_key, options)
    recipients = []
    skip_mod_agent = :"skip_mod_#{user_key}"
    recipients << (user.guest_user? ? user.jrny_guest_user_info[:email] : user.email) unless options[skip_mod_agent]
    recipients << options[:extra_recipients] if options[:extra_recipients].present?
    recipients.flatten.compact.uniq
  end

  # rubocop:disable Cop/CopDisableFinder, Lint/UnusedBlockArgument
  def self.notify_itil_comment(e_notification, mod, note , options={})
    with_liquid_escape(mod) do
      return if options[:notify_emails].blank?
      to_emails, db_users, non_db_users_email = get_recipients(mod, options[:notify_emails])
      send_requester_email(db_users, to_emails, mod, note, e_notification, options)
      db_users.group_by(&:helpdesk_agent).each do |helpdesk_agent, users|
        users.group_by(&:language).each do |language, users|
          recipients = users.map(&:email)
          EmailHelper.batch_emails(recipients) do |batch_receips|
            trigger_email_itil_comment(e_notification, mod, note, to_emails, batch_receips, options, users.first).deliver_custom
          end
        end
      end
      if non_db_users_email.present?
        EmailHelper.batch_emails(non_db_users_email) do |batch_receips|
          trigger_email_itil_comment(e_notification, mod, note, to_emails, batch_receips, options).deliver_custom
        end and return
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Lint/UnusedBlockArgument

  def self.notify_cc_when_added_to_change(mod, recipients)
    e_notification = get_notification(mod, Itil::EmailNotification::CC_EMAIL_ADDED_TO_CHANGE)
    return unless e_notification && e_notification.requester_notification?

    to_emails, db_users, non_db_users_email = get_recipients(mod, recipients)
    return if to_emails.blank?

    db_users.group_by(&:language).each do |_language, users|
      batch_recipients = users.map(&:email)
      EmailHelper.batch_emails(batch_recipients) do |batch_receips|
        deliver_change_cc_notification(e_notification, mod, batch_receips, to_emails, users.first)
      end
    end
    if non_db_users_email.present?
      EmailHelper.batch_emails(non_db_users_email) do |batch_receips|
        deliver_change_cc_notification(e_notification, mod, batch_receips, to_emails)
      end
    end
    return
  end

  def self.deliver_change_cc_notification(e_notification, mod, recipients, to_emails, user = nil)
    email_body = {'change' => mod, 'subject' => mod.subject, 'service_desk_name' => mod.account.portal_name}
    subject, content = e_notification.get_requester_template(user)
    with_mail_locale(user) do
    a_template = Liquid::TemplateWrapper.parse(content)
    a_s_template = Liquid::TemplateWrapper.parse(subject)
    template_metadata = if Account.current&.multiple_portals_itsm_enabled? && mod.try(:requester).present?
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        nil,
        resolution_type: :requester,
        requester: mod.requester,
        workspace: mod.try(:workspace),
        source_portal: mod.try(:source_portal)
      )
    else
      {}
    end
    params = {mod: mod,
               recipients: to_emails,
               email_body: a_template.render(email_body, **template_metadata).html_safe,
               subject: a_s_template.render(email_body, **template_metadata).html_safe,
               smtp_envelope_to: recipients}
    email_notification(params).deliver_custom
    end
  end

  def self.contract_expiry_notification(contract, notification_template)
    to_emails = contract.to_emails
    return if to_emails.blank?
    to_emails, db_users, non_db_users_email = get_recipients(contract, to_emails)
    db_users.group_by(&:language).each do |language, users|
      recipients = users.map(&:email)
      deliver_contract_notification(notification_template, contract, recipients, to_emails, users.first)
    end
    if non_db_users_email.present?
      deliver_contract_notification(notification_template, contract, non_db_users_email, to_emails) and return
    end

  end

  def self.deliver_contract_notification(notification_type, contract, recipients, to_emails, user = nil)
    portal_name = contract.account.portal_name
    subject, content = get_template(notification_type, user)
    email_body = {"contract" => contract, "days" => contract.notify_before, "service_desk_name" => portal_name}
    email_notification({ :mod => contract,
                         :recipients => to_emails,
                         :email_body => content.render(email_body).html_safe,
                         subject: subject.render("contract" => contract, 'service_desk_name' => portal_name).html_safe,
                         :smtp_envelope_to => recipients
                         }).deliver_custom
  end

  def self.contract_submit_notification(contract, notification_template)

    portal_name = contract.account.portal_name
    model_hash =  {"contract" => contract, "service_desk_name" => portal_name}
    approver = contract.approver
    return if approver.nil?
    subject, content = notification_template.get_agent_template(approver)
    template = Liquid::TemplateWrapper.parse(content)
    a_s_template = Liquid::TemplateWrapper.parse(subject)
    liquid_opts = {}
    liquid_opts = approval_liquid_template_metadata(contract, recipient: approver, resolution_type: :task_fulfiller) if Account.current.multiple_portals_itsm_enabled?
    email_notification({ mod: contract,
                         recipients: approver.email,
                         email_body: template.render(model_hash, **liquid_opts).html_safe,
                         subject: a_s_template.render(model_hash, **liquid_opts).html_safe }).deliver_custom and return
  end

  def self.contract_approval_notification(contract, notification_template, status)

    portal_name = contract.account.portal_name
    user = contract.requester
    return if user.nil?
    subject, content = notification_template.get_agent_template(user)
    template = Liquid::TemplateWrapper.parse(content)
    a_s_template = Liquid::TemplateWrapper.parse(subject)
    email_body = {"contract" => contract, "contract_approval" => status, "service_desk_name" => portal_name}
    subject_assigns = {"contract" => contract, 'service_desk_name' => portal_name}
    liquid_opts = {}
    liquid_opts = approval_liquid_template_metadata(contract, recipient: user, resolution_type: :recipient) if Account.current.multiple_portals_itsm_enabled?
    email_notification({ :mod => contract,
                         :recipients => user.email,
                         email_body: template.render(email_body, **liquid_opts).html_safe,
                         subject: a_s_template.render(subject_assigns, **liquid_opts).html_safe
                         }).deliver_custom and return
  end

  def self.asset_expiry_notification(email_notification,ci_type_name,job_date, file_path)

    to_emails = email_notification.notification_settings.to_emails
    to_emails, db_users, non_db_users_email = get_recipients(email_notification, to_emails[:to_email_ids])
    expiry_days = (email_notification.notification_settings.notify_before)/(24*60)
    params = {
      :attachment_name => "#{ci_type_name}_assets_expiry_list_#{job_date.to_s}.csv".freeze,
      :file_path       => file_path,
      :expiry_days     => expiry_days
    }
    headers = {
      :to                           => to_emails,
      :date                         => Time.now,
      "Auto-Submitted"              => "auto-generated",
      "X-Auto-Response-Suppress"    => "DR, RN, OOF, AutoReply"
    }

    db_users.group_by(&:language).each do |language, users|
      recipients = users.map(&:email)
      asset_notification(email_notification, headers, recipients, params, users.first).deliver_custom
    end

    if non_db_users_email.present?
      asset_notification(email_notification, headers, non_db_users_email, params).deliver_custom and return
    end
  ensure
    File.delete(file_path)
  end

  def self.notify_module_creation(notification_type, mod, notify_hash = {}, comment = nil)
    e_notification = get_notification(mod, notification_type)
    if e_notification.agent_notification?
      recipients = e_notification.agents.to_a
      recipients.append(mod.owner) if (mod.owner && !recipients.include?(mod.owner))
        EmailHelper.batch_emails(recipients) do |batch_receips|
          get_user_template(mod,e_notification,batch_receips, construc_email_body(mod, comment),mod.attachments,true,recipients)
        end
    end
    get_user_template(mod, e_notification, [mod.requester], construc_email_body(mod, comment), mod.attachments, true, [], "requester".freeze) if e_notification.requester_notification?
  end

  def self.notify_module_assigned_to_agent(notification_type, mod, notify_hash = {}, comment = nil)
    e_notification = get_notification(mod, notification_type)
    get_user_template(mod, e_notification, [mod.owner], construc_email_body(mod, comment),[], true) if(e_notification.agent_notification? && mod.owner)
  end

  def self.notify_task_dependency_modification(notification_type, mod, comment = nil)
    e_notification = get_notification(mod, notification_type)
    email_body = {"#{mod.class.name.demodulize.downcase}" => mod, 'comment' => comment}
    get_user_template(mod, e_notification, [mod.owner], email_body, [] , true) if e_notification.agent_notification? && mod.owner
  end

  def self.notify_module_assigned_to_group(notification_type, mod, notify_hash = {}, comment = nil, gl_ws_template = false)
    Rails.logger.info "gl_ws_template #{gl_ws_template}"
    e_notification = get_notification(mod, notification_type, gl_ws_template)
    g_agents = mod.group.observer_notification_enabled? ? mod.group.agents : mod.group.assignable_agent_groups.map(&:user)
      EmailHelper.batch_emails(g_agents) do |batch_receips|
        get_user_template(mod, e_notification, batch_receips, construc_email_body(mod, comment), [], true, g_agents) if e_notification.agent_notification? && mod.group
      end
  end
  def self.notify_linking_associations(notification_type, association, mod, notify_hash, comment = nil)
    e_notification = get_notification(mod, notification_type)
    recipients = e_notification.agents.to_a
    recipients.append(mod.owner) if (mod.owner && !recipients.include?(mod.owner))
    EmailHelper.batch_emails(recipients) do |batch_receips|
      get_user_template(mod, e_notification, batch_receips, construc_email_body(mod, comment, association, notify_hash), [], true, recipients) if e_notification.agent_notification?
    end
  end

  def self.notify_module_closure(notification_type, mod, notify_hash ={}, comment = nil)
    e_notification = get_notification(mod, notification_type)
    if e_notification.agent_notification?
      recipients = e_notification.agents.map(&:email)
      recipients.append(notify_hash[:recipients]) if notify_hash[:recipients] &&  !recipients.include?(notify_hash[:recipients])
      EmailHelper.batch_emails(recipients) do |batch_receips|
        get_user_template(mod, e_notification, batch_receips, construc_email_body(mod, comment), [], false, recipients)
      end
    elsif e_notification.requester_notification
      get_user_template(mod, e_notification, notify_hash[:recipients], construc_email_body(mod, comment), [], false, [], "requester".freeze)
    end
  end

  def self.notification_for_detaching_association(notification_type, association, mod, notify_hash = {},comment = nil)
    e_notification = get_notification(mod, notification_type)
    if e_notification.agent_notification?
      recipients = e_notification.agents.to_a
      recipients.append(mod.owner) if (mod.owner && !recipients.include?(mod.owner))
      EmailHelper.batch_emails(recipients) do |batch_receips|
        get_user_template(mod, e_notification, batch_receips, construc_email_body(mod, comment, association, notify_hash), [], true, recipients)
      end
    end
  end

  def self.notification_for_task_modification(notification_type, mod, options={}, comment = nil)
    recipients = []
    options[:notify_task_agent] = true unless options.has_key?(:notify_task_agent)
    options[:notify_taskable_agent] = true unless options.key?(:notify_taskable_agent)
    e_notification = get_notification(mod, notification_type)
    if e_notification.agent_notification?
      recipients << mod.taskable.owner.email if options[:notify_taskable_agent] && mod.taskable.owner
      if mod.owner
        recipients << mod.owner.email if options[:notify_task_agent]
        recipients << options[:extra_recipients] unless options[:extra_recipients].blank?
      end
      EmailHelper.batch_emails(recipients) do |batch_receips|
        get_user_template(mod, e_notification, batch_receips, construc_email_body(mod, comment), [], false, recipients)
      end
    end
  end

  def self.notify_association_owners(notification_type, mod, association, notify_hash = {}, comment = nil)
    e_notification = get_notification(mod, notification_type)
    get_user_template(mod, e_notification, notify_hash[:recipients], construc_email_body(mod, comment, association, notify_hash), [], false, [], "agent".freeze, workspace_for_notification: association.try(:workspace))  if e_notification.agent_notification?
    get_user_template(mod, e_notification, notify_hash[:recipients], construc_email_body(mod, comment, association, notify_hash), [], false, [], "requester".freeze, requester_for_notification: association.try(:requester), workspace_for_notification: association.try(:workspace)) if e_notification.requester_notification?

  end

   def self.notify_change_agent_on_cab_submit(notification_type, change, cab_members, comment = nil)
    e_notification = get_notification(change, notification_type)
    if e_notification.agent_notification?
      email_body = {'change' => change, 'comment' => comment, 'cab_selected_members' => cab_members.join(", ")}
      get_user_template(change, e_notification, [change.owner], email_body, [], true)  if change.owner
    end
  end

  def self.workflow_failure(mod,options)
    method, mod_name =  mod.is_a?(Itil::Change) ? ["itil_change_url", "change"] : ["helpdesk_ticket_url", "service_request"]
    link = Rails.application.routes.url_helpers.safe_send(method, mod, :host => mod.account.host, :protocol=> mod.account.url_protocol)
    link = "<a href=#{link}>[##{options[:id]}]</a>"
    language = mod.owner.language || mod.account.language
    params = { mod: mod, recipients: mod.owner.email, subject: I18n.t("admin.workflow.approval_failure.subject", id: options[:id], locale: language).html_safe,
               email_body: I18n.t("admin.workflow.approval_failure.#{mod_name}_description", agent_name: mod.owner.name, link: link, email: options[:email], helpdesk_name: mod.account.portal_name, locale: language).html_safe }
    email_notification(params).deliver_custom and return
  end

  def self.cab_summary_email(window,emails,subject,content)
    params = {}
    params[:mod] = window
    params[:to_emails] = emails
    params[:subject] = subject
    params[:content] = content.html_safe
    cab_reminder_email(params).deliver_custom and return
  end

  def self.cab_agenda_reminder(window, user)
    params = {}
    account = window.account
    user = account.users.select(:id, :name, :time_zone, :email).find(window.last_updated_by)
    params[:to_emails] = user.email
    params[:mod] = window
    params[:subject] = "Reminder for Upcoming #{window.name} CAB Meeting"
    url = "#{account.url_protocol}://#{account.full_domain}/itil/cab_meetings/#{window.id}"
    meeting_time = window.start_time.in_time_zone(account.time_zone).strftime(account.date_type(:short_day_with_time_and_zone))
    content = "Hello #{user.name},<br/><br/> This is a gentle reminder for the #{window.name} CAB Meeting scheduled on #{meeting_time}.<br>"
    content << "You can add or review Changes to be discussed during the CAB meeting <a href='#{url}' target='_blank'>here</a>.<br><br>"
    content << "Regards,<br> #{account.portal_name} Team"
    params[:content] = content.html_safe
    cab_reminder_email(params).deliver_custom and return
  end

  def self.cab_member_reminder(window, emails, reminder = false)
    return false if (Account.current.installed_app_data("google_calendar")&.configs_cab_meetings && window.change_event.additional_info["add_to_gcal"] ) || Account.current.installed_app_data("office365")&.configs_cab_meetings
    params = {}
    reminder_info = window.change_event.reminder_info["meeting_reminder"]
    content = reminder_info["description"]
    subject = reminder_info["subject"]
    params[:mod] = window
    params[:content] = cab_reminder_content(content, window)
    params[:subject] = reminder.present? ? subject.prepend(I18n.t('cab_meeting.invite.reminder').html_safe) : subject
    params[:to_emails] = emails
    cab_reminder_email(params).deliver_custom and return
  end

  def self.cab_reminder_content(content, window)
    current_user = User.current
    User.reset_current_user if current_user
    template = Liquid::TemplateWrapper.parse(content).render({"cab_meeting" => window, "service_desk_name" => window.account.portal_name}).html_safe
    User.current = current_user
    template
  end

  # rubocop:disable Cop/CopDisableFinder, Style/HashSyntax
  def self.notify_approval_process(notification_type, approvable, approval,comment = nil)
    with_liquid_escape(approvable) do
      recipients = (approvable.responder && approvable.responder.email)
      return if recipients.blank?
      e_notification = get_notification(approvable, notification_type)
      if e_notification.agent_notification?
        lang = e_notification.return_template(DynamicNotificationTemplate::CATEGORIES[:agent], approvable.responder.language).present? ? approvable.responder.language : approvable.account.language
        status = Itil::Approval.translate_status_by_key(approvable.approval_status, lang)
        subject, content = e_notification.get_agent_template(approvable.responder)
        approval = approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys, subject: subject, content: content) if fetch_approval_placeholder_data?(approvable)
        I18n.with_locale(lang) do
          email_body = {"#{approvable.class.name.demodulize.downcase}" => approvable, 'approval' => approval,
            'comment' => comment, 'change_approval' => status, 'service_request_approval' => status, 'purchase_order_approval' => status , 'service_desk_name' => approvable.account.portal_name}
          a_template = Liquid::TemplateWrapper.parse(content)
          a_s_template = Liquid::TemplateWrapper.parse(subject)
          liquid_opts = {}
          liquid_opts = approval_liquid_template_metadata(approvable, recipient: approvable.responder, resolution_type: :task_fulfiller) if Account.current.multiple_portals_itsm_enabled?
          params = {:mod => approvable,
                 :recipients => recipients,
                 :email_body => a_template.render(email_body, **liquid_opts).html_safe,
                 :subject => a_s_template.render(email_body, **liquid_opts)
               }
          params[:attachment] = approvable_attachments(approvable) if content.match?('{{include_attachments}}')

          assign_ticket_id_and_notification_type(params, approvable, notification_type)
          email_notification(params).deliver_custom
        end
        return
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Style/HashSyntax

  # rubocop:disable Cop/CopDisableFinder, Style/HashSyntax
  def self.notify_approval_to_requester(notification_type, approvable, approval)
    with_liquid_escape(approvable) do
      recipients = (approvable.requester.email)
      e_notification = get_notification(approvable, notification_type)
      if e_notification.requester_notification?
        lang = e_notification.return_template(DynamicNotificationTemplate::CATEGORIES[:requester], approvable.requester.language).present? ? approvable.requester.language : approvable.account.language
        status = Itil::Approval.translate_status_by_key(approvable.approval_status, lang)
        subject, content = e_notification.get_requester_template(approvable.requester)
        approval = approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys, subject: subject, content: content) if fetch_approval_placeholder_data?(approvable)
        I18n.with_locale(lang) do
          email_body = {approvable.class.name.demodulize.downcase.to_s => approvable, 'approval' => approval, 'change_approval' => status, 'service_request_approval' => status, 'service_desk_name' => approvable.account.portal_name }
          a_template = Liquid::TemplateWrapper.parse(content)
          a_s_template = Liquid::TemplateWrapper.parse(subject)
          liquid_opts = {}
          liquid_opts = approval_liquid_template_metadata(approvable, recipient: approvable.requester, resolution_type: :recipient) if Account.current.multiple_portals_itsm_enabled?
          params = {:mod => approvable,
                   :recipients => recipients,
                   :email_body => a_template.render(email_body, **liquid_opts).html_safe,
                   :subject => a_s_template.render(email_body, **liquid_opts).html_safe}
          assign_ticket_id_and_notification_type(params, approvable, notification_type)
          email_notification(params).deliver_custom
        end
        return
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Style/HashSyntax

  def self.task_reminder_mail(notification_type, task, comment=nil)
    recipients = task.owner ? [task.owner] : task.group_id ? (task.group.observer_notification_enabled? ? task.group.agents : task.group.assignable_agent_groups.map(&:user)) : []
    e_notification = get_notification(task, notification_type)
    if e_notification.agent_notification?
      get_user_template(task, e_notification, recipients, construc_email_body(task, comment), [], true) if recipients.present?
    end
  end

  def self.notify_agents_for_task_ola_resolution_overdue(task, agents)
    notification_template = get_notification(task, EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION)
    get_user_template(task, notification_template, agents, construc_email_body(task, nil), [], true) if agents.present?
  end

  def self.journey_approval_email_placeholder(data_hash, approval)
    return data_hash unless approval&.approvable.is_a?(JourneyRequestActivity)

    data_hash['request'] = approval.approvable
    data_hash
  end

  def self.notify_approval_member(notification_type, approval, email_content = nil, comment = nil,from = nil)
    mod = approval.approvable.is_a?(Helpdesk::PostIncidentReport) ? approval.approvable.ticket : approval.approvable
    with_liquid_escape(mod) do
      global_ws_template = approval.approvable.is_a?(JourneyRequestActivity)
      e_notification = get_notification(approval, notification_type, global_ws_template)
      if e_notification.agent_notification?
        user = approval.member
        with_mail_locale(user) do
        subject, content = e_notification.get_agent_template(user)
        email_content = Helpdesk::HtmlSanitizer.sanitize_article(email_content).gsub('%7B', '{').gsub('%7D', '}') if email_content
        a_template = Liquid::TemplateWrapper.parse(email_content || content)
        a_s_template = Liquid::TemplateWrapper.parse(subject)
        mod_name = approval.approvable.class.name.demodulize.downcase
        # :nocov:
        approval = approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys, subject: subject, content: email_content || content) if fetch_approval_placeholder_data?(approval.approvable)
        # :nocov:
        data_hash = {'approval' => approval, 'service_desk_name' => approval.account.portal_name, 'comment' => comment,
                     "#{mod_name}" => approval.approvable }
        # Expose associated ticket placeholders for PIR approvals
        data_hash['ticket'] = approval.approvable.ticket if approval.approvable.is_a?(Helpdesk::PostIncidentReport)
        journey_approval_email_placeholder(data_hash, approval)
        template_metadata = approval_resolve_template_metadata(approval, user)
        data_hash['service_desk_name_source'] = { entity: approval.approvable, recipient: user } if approval.approvable.is_a?(JourneyRequestActivity)
        apply_resolved_portal_service_desk_name!(data_hash, template_metadata) if approval.approvable.is_a?(JourneyRequestActivity)
        # Currently here cab_selected_members placeholder is being used to render the names of all the members of the current approval level
        if approval.approvable.is_a?(Itil::Change)
          data_hash['cab_selected_members'] =
            if Account.current.approvals_writes_to_service?
              User.where(id: approval.cab_selected_members).pluck(:name).join(',')
            else
              approval.approvable.nth_level_approval_members(approval.level_id).join(', ')
            end
        end
        # :nocov:
        email_subject = a_s_template.render(data_hash, **template_metadata)
        email_body = a_template.render(data_hash, **template_metadata).html_safe
        params = {mod: approval, from: from, notification_type: notification_type, recipients: user.email,
                  email_body: email_body, subject: email_subject, email_type: TRANSACTION}
        template = (email_content || content).match('{{include_attachments}}')
        file_hash = {subject: email_subject, content: email_body, dynamic_placeholder: (template ? "{{include_attachments}}" : '')}
        CloudAdapter::Storage.store(Itil::Approval.approval_file_name(approval.account_id, approval.id), file_hash.to_json,
                                   S3_CONFIG[:bucket])
        params[:attachment] = approvable_attachments(approval.approvable) if template
        params[:ticket_display_id] = data_hash[mod_name].display_id if mod_name.eql?('ticket')
        email_notification(params).deliver_custom
        end
        return
      end
    end
  end

  # rubocop:disable Cop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def self.notify_approval_member_for_non_default_template(approval, notification, from = nil, content = nil, subject = nil, default_template)
    with_liquid_escape(approval&.approvable) do
      member_user = approval.member

      with_mail_locale(member_user) do
      # :nocov:
      approval = approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys, subject: subject, content: content) if fetch_approval_placeholder_data?(approval.approvable)
      mod_name = approval.approvable.class.name.demodulize.downcase
      data_hash = { 'approval' => approval, 'service_desk_name' => approval.account.portal_name,
        "#{mod_name}" => approval.approvable, 'current_date_and_time' => Time.zone.now.strftime(Account.current.date_type(:short_day_with_time_and_zone)), 'current_date_and_time_iso' => current_date_and_time_in_iso }
      doer = Account.current.all_users.where(deleted: false, blocked: false).find_by(id: Thread.current[:observer_doer_id]) if Thread.current[:observer_doer_id]
      data_hash.merge!('event_performer_id' => doer.id, 'event_performer_name' => doer.name, 'event_performer_email' => doer.email) if doer
      journey_approval_email_placeholder(data_hash, approval)
      template_metadata = approval_resolve_template_metadata(approval, member_user)
      data_hash['service_desk_name_source'] = { entity: approval.approvable, recipient: member_user } if approval.approvable.is_a?(JourneyRequestActivity)
      apply_resolved_portal_service_desk_name!(data_hash, template_metadata) if approval.approvable.is_a?(JourneyRequestActivity)
      data_hash['approval_link'] = approval_public_url(approval, template_metadata)
      content.concat('<br /><a href="{{approval_link}}"><b>Click here</b></a> to take action</br><br />')
      # Currently here cab_selected_members placeholder is being used to render the names of all the members of the current approval level
      if approval.approvable.is_a?(Itil::Change)
        data_hash['cab_selected_members'] =
          if Account.current.approvals_writes_to_service?
            User.where(id: approval.cab_selected_members).pluck(:name).join(',')
          else
            approval.approvable.nth_level_approval_members(approval.level_id).join(', ')
          end
      end
      # :nocov:
      email_subject = Liquid::TemplateWrapper.parse(subject).render(data_hash, **template_metadata)
      email_body = Liquid::TemplateWrapper.parse(content).render(data_hash, **template_metadata)
      params = {mod: approval,  from: from, notification_type: notification, recipients: approval.member.email,
                email_body: email_body, subject: email_subject, email_type: TRANSACTION}
      template = (subject || content).match('{{include_attachments}}')
      file_hash = {subject: email_subject, content: email_body, dynamic_placeholder: (template ? '{{include_attachments}}' : '')}
      CloudAdapter::Storage.store(Itil::Approval.approval_file_name(approval.account_id, approval.id), file_hash.to_json,
                                  S3_CONFIG[:bucket])
      params[:attachment] = approvable_attachments(approval.approvable) if template
      params[:ticket_display_id] = data_hash[mod_name].display_id if mod_name.eql?('ticket')
      email_notification(params).deliver_custom
      # :nocov:
      end
      return
    end

  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def self.integration_activation(params)
    current_account = Account.current
    params[:app] = params[:app] || "slack".freeze #to support backward compatible, should be removed in next deployment
    installed_app = current_account.installed_app_data(params[:app])
    activated_agents_list = installed_app.user_credentials.map { |user_credential| user_credential.user_id }
    not_activated_agents = current_account.agents_from_cache.reject { |agent| activated_agents_list.include? agent.user_id}
    not_activated_agents.each do |agent|
      integration_activation_mail(current_account, agent, params).deliver_custom
    end
    # hack for delayed jobs to not try and trigger an email
    return nil
  end

  def notify_approval_status(approval, from, to, approval_access = true, remark, message_id)
    mod = approval.approvable.is_a?(Helpdesk::PostIncidentReport) ? approval.approvable.ticket : approval.approvable
    Itil::Notifier.with_liquid_escape(mod) do
      begin
        account = approval.account
        workspace = approval.workspace
        user = account.users.find_by(email: to).make_current
        set_locale
        email_config = Account.current.email_configs.find_by(reply_email: from) || Account.current.primary_email_config
        ActionMailer::Base.set_email_config email_config
        notification_type = Approval::Utils.get_approval_notification_type(approval.approvable)
        e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
        a_s_template = Itil::Notifier.get_template(e_notification, user)[0]
        approvable = approval.approvable
        approvable = Helpdesk::Archived::Ticket.get_sudo_archived_object(approvable) if approvable.is_a?(Helpdesk::ArchivedDB::Ticket)
        # :nocov:
        approval = self.class.approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys) if self.class.fetch_approval_placeholder_data?(approvable)
        # :nocov:
        data_hash = {'approval' => approval, 'service_desk_name' => approval.account.portal_name,
                     "#{approval.approvable.class.name.demodulize.downcase}" => approvable}

        # Expose associated ticket placeholders for PIR approvals
        data_hash['ticket'] = approval.approvable.ticket if approval.approvable.is_a?(Helpdesk::PostIncidentReport)

        template_metadata = self.class.send(:approval_resolve_template_metadata, approval, user)
        data_hash['service_desk_name_source'] = { entity: approvable, recipient: user } if approvable.is_a?(JourneyRequestActivity)
        self.class.send(:apply_resolved_portal_service_desk_name!, data_hash, template_metadata) if approvable.is_a?(JourneyRequestActivity)

        # :nocov:
        email_subject = a_s_template.render(data_hash, **template_metadata).html_safe
        # :nocov:

        headers = {
          :subject                    => CGI.unescapeHTML(email_subject),
          :to                         => to,
          :from                       => email_config.friendly_email,
          :date                       => Time.zone.now,
          REPLY_TO                    => from,
          AUTO_SUBMITTED              => AUTO_GENERATED,
          AUTO_RESPONSE_SUPPRESS      => AUTO_REPLY
        }
        headers["In-Reply-To"] = headers["References"] = message_id if message_id.present?
        headers.merge!(make_header("Approval status notification", account.id))

        @approval_key = approval_status_content(approval, approval_access, user, remark)

        mail(headers) do |part|
          part.html do
            @hidden_identifier = hidden_ticket_identifier(approval)
            @hidden_approval_content = hidden_approval_content(approval, headers[:subject], headers[:from], @approval_key, I18n.locale)
            render "notify_approval_status", formats: [:html]
          end
        end
      ensure
        User.reset_current_user
        I18n.locale = I18n.default_locale
      end
    end
  end

  def docusign_contract_notification(contract, recipient_name)
    configure_email_config(contract) #called only for smtp settings, reply email is not needed.

    from_email = contract.account.system_user_from_cache.email
    contract_url = Liquid::TemplateWrapper.parse('{{contract.url}}').render({"contract" => contract})
    portal_name = contract.account.portal_name

    headers = {
      :subject                        => "Contract Signature Status",
      :to                             => contract.requester.email,
      :from                           => from_email,
      :date                           => Time.now,
      "Reply-to"                      => "#{from_email}",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Contract notification", contract.account.id))

    @contract_name = contract.contract_number
    @contract_url = contract_url
    @recipient_name =  recipient_name
    @helpdesk_name = portal_name

    mail(headers) do |part|
      # part.text { render "docusign_reject_esign.plain" }
      part.html { render "docusign_reject_esign", formats: [:html] }
    end
  end

  def notify_requesters_import(user, results)

    reply_to = configure_email_config(user)

    headers = {
      :subject                        => user.account.features_included?(:msp_plugin) ? "Contacts Import Notification" : "Requesters Import Notification",
      :to                             => user.email,
      :from                           => reply_to,
      :date                           => Time.now,
      "Reply-to"                      => "#{reply_to}",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Requester import notification", user.account.id))
    @result = results

    mail(headers) do |part|
      # part.text { render "notify_requesters_import.plain" }
      part.html { render "notify_requesters_import", formats: [:html] }
    end
  end

  def notify_approval_member_delegatee(approval, from = nil, email_subject = nil, default_template = nil)
    return if !(approval.delegatee && approval.delegatee.email)
    mod = approval.approvable
    from = configure_email_config(approval,from)

    # Use strategy-based translation for subject (handles MSP overrides)
    subject = if Account.current.parallel_approvals? && default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE
      email_subject
    else
      CustomTranslate.by_strategy('email_notifications.delegated_approval_subject', ticket_id: mod.human_display_id, ticket_subject: mod.subject)
    end

    headers = {
      :subject                    => subject,
      :to                         => approval.delegatee.email,
      :from                       => from,
      :date                       => Time.now,
      "Reply-to"                  => from,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header('Approval member delegatee notification', approval.account.id, TRANSACTION))
    approval = self.class.approval_placeholder_data(approval: approval, fields: APPROVAL_TEMPLATE_DATA.keys, subject: subject) if self.class.fetch_approval_placeholder_data?(mod)
    @approval = approval

    mail(headers) do |part|
      part.html {
        @hidden_approval_content = hidden_approval_content(@approval, headers[:subject], headers[:from], nil, @approval.delegatee.language)
        render "notify_#{approval.approvable_type.demodulize.downcase}_approval_delegatee", formats: [:html]
      }
    end
  end

  def self.purchase_order_overdue_notification(purchase_order)
    e_notification = get_notification(purchase_order, Itil::EmailNotification::PURCHASE_ORDER_OVERDUE_NOTIFICATION)
    user = User.find(purchase_order.user_id)
    subject, content = e_notification.get_agent_template(user)
    a_template = Liquid::TemplateWrapper.parse(content)
    a_s_template = Liquid::TemplateWrapper.parse(subject)
    liquid_opts = {}
    liquid_opts = approval_liquid_template_metadata(purchase_order, recipient: user, resolution_type: :task_fulfiller) if Account.current.multiple_portals_itsm_enabled?
    params = {mod: purchase_order,
              notification_type: Itil::EmailNotification::PURCHASE_ORDER_OVERDUE_NOTIFICATION,
              recipients: user.email,
              email_body: a_template.render({
                'service_desk_name' => purchase_order.account.portal_name,
                "purchaseorder" => purchase_order
              }, **liquid_opts).html_safe,
              subject: a_s_template.render({
                'service_desk_name' => purchase_order.account.portal_name,
                "purchaseorder" => purchase_order
              }, **liquid_opts).html_safe,
              email_type: TRANSACTION}

    email_notification(params).deliver_custom and return
  end

  def self.purchase_order_sr_notification(purchase_order, service_req, type)
    e_notification = get_notification(purchase_order, type)
    user = User.find(purchase_order.user_id)
    subject, content = e_notification.get_agent_template(user)
    a_template = Liquid::TemplateWrapper.parse(content)
    a_s_template = Liquid::TemplateWrapper.parse(subject)
    assignee = User.find(service_req.responder_id)
    liquid_opts = {}
    liquid_opts = approval_liquid_template_metadata(purchase_order, recipient: assignee, resolution_type: :task_fulfiller) if Account.current.multiple_portals_itsm_enabled?
    params = {
        mod: purchase_order,
        notification_type: type,
        recipients: assignee.email,
        email_body: a_template.render({
          'service_desk_name' => purchase_order.account.portal_name,
          'SR' => service_req,
          "purchaseorder" => purchase_order
        }, **liquid_opts).html_safe,
        subject: a_s_template.render({
          'service_desk_name' => purchase_order.account.portal_name,
          'SR' => service_req,
          "purchaseorder" => purchase_order
        }, **liquid_opts).html_safe,
        email_type: TRANSACTION
    }
    email_notification(params).deliver_custom and return
  end

  def contract_submit_notification_delegatee(contract)
    return if !(contract.delegatee && contract.delegatee.email)
    from = contract.account.default_friendly_email
    headers = {
      :subject                    => "Request for #{contract.type_name} approval notification",
      :to                         => contract.delegatee.email,
      :from                       => from,
      :date                       => Time.now,
      "Reply-to"                  => from,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Contract submit notification", contract.account.id))

    @contract = contract

    mail(headers) do |part|
      part.html {
        render "contract_submit_notification_delegatee", formats: [:html]
      }
    end
  end

  def notify_delegatee(delegate)
    return if !(delegate.delegatee && delegate.delegatee.email)
    set_email_config
    from = delegate.account.default_friendly_email

    # Use strategy-based translation for subject (handles MSP overrides)
    subject = CustomTranslate.by_strategy('email_notifications.delegate_notification_subject', delegate_user_name: delegate.user.name)
    headers = {
      :subject                    => subject,
    :to                         => delegate.delegatee.email,
      :from                       => from,
      :date                       => Time.now,
      "Reply-to"                  => from,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Delegatee notification", delegate.account.id))

    @delegate = delegate

    mail(headers) do |part|
      part.html {
        render "notify_delegatee", formats: [:html]
      }
    end
  end

  def delegatee_converted_notification_to_delegator(delegate, delegatee_name)
    return if !(delegate.user && delegate.user.email)
    from = delegate.account.default_friendly_email
    headers = {
      :subject                    => "Status Change: Delegated Approvals",
      :to                         => delegate.user.email,
      :from                       => from,
      :date                       => Time.now,
      "Reply-to"                  => from,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Delegatee converted notification", delegate.account.id))

    @delegate = { delegator_name: delegate.user.name, delegatee_name: delegatee_name, portal_name: delegate.account.portal_name}

    mail(headers) do |part|
      part.html {
        render "delegatee_converted_notification_to_delegator", formats: [:html]
      }
    end
  end

  def cab_reminder_email(params)
    account = params[:mod].account
    from = configure_email_config(params[:mod])
    headers = {
        :subject                    => params[:subject],
        :to                         => params[:to_emails],
        :from                       => from,
        :date                       => Time.now,
        "Reply-to"                  => from,
        "Auto-Submitted"            => "auto-generated",
        "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    @body = params[:content]
    headers.merge!(make_header("Email notification", account.id))

    mail(headers) do |part|
      part.html {
        render "email_notification", formats: [:html]
      }
    end
  end


  def email_notification(params)
    @account = params[:mod].account

    from_email = configure_email_config(params[:mod],params[:from])
    headers = {
      :subject                        => CGI.unescapeHTML(params[:subject]),
      :to                             => params[:recipients],
      :from                           => from_email,
      cc: params[:cc_emails],
      bcc: params[:bcc_emails],
      :date                           => Time.now,
      "Reply-to"                      => "#{from_email}",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    email_type_text = get_notification_type_text(@account, params[:notification_type]) if params[:ticket_display_id]
    email_type_text ||= "Email notification"
    headers.merge!(make_header(email_type_text, @account.id, params[:email_type], params[:ticket_display_id]))
    planning_attachments = handle_planning_attachments(params[:mod], params[:orig_content]) if params[:orig_content] && params[:mod].is_a?(Itil::Change)
    attachment_list = params[:attachment]
    attachment_list = attachment_list.to_a.concat(planning_attachments) if planning_attachments
    @body = Helpdesk::HtmlSanitizer.plain(params[:email_body])
    @body_html = generate_body_html(params[:email_body])
    @body_html = update_text(@body_html) if Account.current.features_included?(:private_inline)

    attachment_list && attachment_list.each do |a|
      attachments[a.content_file_name] = {
        :mime_type => a.content_content_type,
        :content => Paperclip.io_adapters.for(a.content).read
      }
    end

    message = mail(headers) do |part|
      part.text {
        render "email_notification",
        formats: [:text]
      }
      part.html {
        @hidden_identifier = hidden_ticket_identifier(params[:mod])
        @hidden_approval_content = hidden_approval_content(params[:mod], headers[:subject], headers[:from])
        render "email_notification",
        formats: [:html]
      }
    end

    # only emails set in smtp_envelope_to recieves an email
    if params[:smtp_envelope_to].present? && @account.features_included?(:dynamic_content)
      message.smtp_envelope_to = params[:smtp_envelope_to]
    end
    message
  end

  def announcement_activation_mail(announcement, params)
    @current_account = Account.current || announcement.account
    from_email = configure_email_config(announcement)
    headers = {
      :subject                        => announcement.title,
      :bcc                            => params[:recipients],
      :from                           => from_email,
      :date                           => Time.now,
      "Reply-to"                      => "#{from_email}",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Announcement activation mail", @current_account.id, TRANSACTION))

    @body = generate_body_html(announcement.first_post.body_html)
    resolved_portal = Email::PortalResolver.resolve(resolution_type: :workspace, workspace: announcement.workspace) if @current_account.multiple_portals_itsm_enabled?
    host = resolved_portal&.host || params[:portal_url] || @current_account.host
    protocol = resolved_portal&.url_protocol || @current_account.url_protocol
    @url = support_announcement_url(id: announcement.id, host: host, protocol: protocol)
    mail(headers) do |part|
      # part.text { render "announcement_activation_mail.plain" }
      part.html { render "announcement_activation_mail", formats: [:html] }
    end
  end

  def integration_activation_mail(account, agent, params)
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    from_email = email_config.friendly_email

    headers = {
      :subject                        => params[:subject],
      :to                             => agent.email,
      :from                           => from_email,
      :date                           => Time.now,
      "Reply-to"                      => "#{from_email}",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Slack activation mail", account.id))

    @body = {:agent => agent, :account => account, :params => params}
    mail(headers) do |part|
      # part.text { render "slack_activation_mail.plain" }
      part.html {
        render "#{params[:app]}_activation_mail", formats: [:html]
      }
    end
  end

  def va_activation_reminder_email(account, options)
    @body = options[:body]
    I18n.locale = options[:locale]
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    from_email = email_config.friendly_email
    headers = {
      :subject                        => options[:subject],
      :to                             => options[:recipient],
      :from                           => from_email,
      :date                           => Time.current,
      "Reply-to"                     => email_config.random_noreply_email,
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("VA activation reminder", account.id))
    template = options[:body][:platform].eql?("support_portal") ? "va_activation_reminder_portal" : "va_activation_reminder"
    mail(headers) do |part|
      part.html { render template, formats: [:html] }
    end
  end
  def va_org_wide_enablement_email(account, options)
    @body = options[:body]
    I18n.locale = options[:locale]
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    from_email = email_config.friendly_email
    headers = {
      :subject                        => options[:subject],
      :bcc                            => options[:recipients],
      :from                           => from_email,
      :date                           => Time.current,
      "Reply-to"                     => email_config.random_noreply_email,
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("VA Org Wide activation", account.id))
    mail(headers) do |part|
      part.html { render "va_org_wide_enablement", formats: [:html] }
    end
  end

  def va_test_user_onboarding_email(account, options)
    @body = options[:body]
    I18n.locale = options[:locale]
    scope = options[:scope]
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    from_email = email_config.friendly_email
    headers = {
      :subject                        => options[:subject],
      :to                             => options[:recipient],
      :from                           => from_email,
      :date                           => Time.current,
      "Reply-to"                     => email_config.random_noreply_email,
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("VA Test User OnBoarding", account.id))
    mail(headers) do |part|
      part.html { render "va_testing_user_onboarding_#{scope}", formats: [:html] }
    end
  end

  def default_notification(params)
    from_email = configure_email_config(params[:ticket])
    headers = {
      :subject                    => params[:subject],
      :to                         => params[:recipients],
      :from                       => from_email,
      :date                       => Time.now,
      "Reply-to"                  => from_email,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    email_type_text = get_notification_type_text(params[:ticket].account, params[:notification_type], 'Default Notification')
    headers.merge!(make_header(email_type_text, params[:ticket].account.id, nil, params[:ticket].display_id))
    @body = generate_body_html(params[:email_body_html])
    mail(headers) do |part|
      part.html {
        @hidden_identifier = hidden_ticket_identifier(params[:ticket])
        render "email_notification", formats: [:html]
      }
    end
  end

  def agent_stage_notification(params)
    from_email = configure_email_config(params[:ticket])
    headers = {
      :subject                    => params[:subject],
      :to                         => params[:recipients],
      :from                       => from_email,
      :date                       => Time.now,
      "Reply-to"                  => from_email,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Agent stage notification", params[:ticket].account.id))

    @body = params

    mail(headers) do |part|
      part.html {
        render "agent_stage_notification", formats: [:html]
      }
    end
  end

  def requester_delivered_item_reminder_notification(params)
    params[:ticket] = Helpdesk::Ticket.find_by(display_id: params[:ticket_id])
    from_email = configure_email_config(params[:ticket])
    headers = {
      :subject                    => params[:subject],
      :to                         => params[:recipients],
      :from                       => from_email,
      :date                       => Time.now,
      "Reply-to"                  => from_email,
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header(params[:reminder] ? "Requester Item Return notification" : "Requester Item Past Return notification", params[:ticket].account_id, SYSTEM))

    @body = params

    mail(headers) do |part|
      part.html {
        if params[:reminder]
          render "requester_item_reminder_notification", formats: [:html]
        else
          render "requester_item_past_reminder_notification", formats: [:html]
        end
      }
    end
  end

  def self.send_requester_email(db_users, to_emails, mod, note, e_notification, options)
    requester = db_users.find { |user| user.id == mod.requester_id }
    return unless requester
    db_users.delete(requester)
    to_emails.delete(requester.email)
    trigger_email_itil_comment(e_notification, mod, note, requester.email, requester.email, options, requester).deliver_custom
  end

  def trigger_email_itil_comment(e_notification, mod, note, to_emails, recipients, options, user = nil)
    reply_email = configure_email_config(mod)
    module_name = mod.class.name.demodulize.downcase
    private_tag = note.private? ? "private_note" : "" if module_name.eql?("ticket".freeze) || module_name.eql?("change".freeze)
    template = return_template(e_notification, mod, user)
    subject, a_template = Itil::Notifier.send(template, e_notification, user)
    # ToDo: validate for non db users, agents and non requester recipients
    Rails.logger.info("template: #{template}, user: #{user&.id}, e_notification: #{e_notification.try(:notification_type)}")
    Rails.logger.info("mod type #{mod.class.name}")
    template_metadata = if template == :get_requester_template && Account.current.multiple_portals_itsm_enabled?
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        nil,
        resolution_type: :requester,
        requester: mod.try(:requester),
        workspace: mod.try(:workspace),
        source_portal: mod.try(:source_portal)
      )
    elsif template == :get_template && user.nil? && mod.try(:requester).present? && Account.current.multiple_portals_itsm_enabled?
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        nil,
        resolution_type: :non_user,
        requester: mod.try(:requester),
        workspace: mod.try(:workspace),
        source_portal: mod.try(:source_portal)
      )
    elsif mod.is_a?(Helpdesk::Ticket) && user.present?
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', user)
    else
      {}
    end

    self.class.with_mail_locale(user) do
    subject = subject.render("#{module_name}" => mod, **template_metadata).html_safe
    headers = {
      :subject                       => CGI.unescapeHTML(subject),
      :from                          => reply_email,
      :to                            => to_emails,
      :date                          => Time.now,
      "Reply-to"                     => "#{reply_email}",
      "Message-ID"                   => "<#{Mail.random_tag}.#{::Socket.gethostname}@#{private_tag}.#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers[EMAIL_CONTEXT_HEADER] = 'wf_agent_comment_email' if options[:skip_wf_agent_comment_email_failure]
    email_type_text = get_notification_type_text(mod.account, e_notification.notification_type, 'Comment notification') if module_name.eql?('ticket')
    email_type_text ||= 'Comment notification'
    headers.merge!(make_header(email_type_text, mod.account.id, TRANSACTION, mod.display_id, note.id))
    @account = note.account
    @cloud_files = note.cloud_files
    render_hash = {"#{module_name}" => mod, 'note' => note, 'service_desk_name' => mod.account.portal_name, 'current_user_name' => options[:current_user_name], 'note_body' => generate_body_html(note.body_html)}
    render_hash['approval'] = mod.get_final_approval if mod.respond_to?(:approvals) && a_template.is_a?(String) && a_template =~ /approval/i
    @body = a_template.render(render_hash, **template_metadata).html_safe
    @body = update_text(@body) if Account.current.features_included?(:private_inline)

    attachments_method = note.is_a?(Helpdesk::Note) ? :all_attachments : :attachments
    note.safe_send(attachments_method).each do |a|
      attachments[a.content_file_name] = {
        :mime_type => a.content_content_type,
        :content => Paperclip.io_adapters.for(a.content).read
      }
    end

    message = mail(headers) do |part|
      part.text {
        render "notify_agent", formats: [:text]
      }
      part.html {
        @hidden_identifier = hidden_ticket_identifier(mod)
        render "notify_agent", formats: [:html]
      }
    end
    if mod.account.features_included?(:dynamic_content)
      message.smtp_envelope_to = recipients
    end
    message
    end
  end

  def asset_notification(email_notification, headers, recipients, params, user = nil)
    mailbox_reply_mail = configure_email_config(email_notification)
    #if custom mailbox is configured from address is set as the mailbox address otherwise system-norelpy will be the from address
    from_email = (get_email_config(email_notification).smtp_mailbox.blank? ? email_notification.account.system_user_email : mailbox_reply_mail)
    subject, template = Itil::Notifier.get_template(email_notification, user)
    @body = template.render('service_desk_name' => email_notification.account.portal_name, 'days' => params[:expiry_days]).html_safe

    headers.merge!({
                     :subject                     => subject.render.html_safe,
                     :from                         => from_email,
                     "Reply-to"                    => "#{from_email}"
    })
    @account = email_notification.account
    headers.merge!(make_header("Asset expiry notification", @account.id))

    attachments[params[:attachment_name]] = {
      :mime_type => "text/csv",
      :content => File.read(params[:file_path])
    }
    message = mail(headers) do |part|
      # part.text { render "asset_expiry_notification.plain" }
      part.html { render "asset_expiry_notification", formats: [:html] }
    end
    if email_notification.account.features_included?(:dynamic_content)
      message.smtp_envelope_to = recipients
    end
    message
  end

  def article_approval_notification(approval)
    approval_member = approval.member
    account = approval.account
    email_config = account.primary_email_config
    approvable = approval.approvable
    requested_for = approvable.user.name
    ActionMailer::Base.set_email_config email_config
    headers = {
      :subject                       => "Article Submitted for Approval",
      :from                          => email_config.friendly_email,
      :to                            => approval_member.emails,
      :date                          => Time.now,
      "Reply-to"                     => email_config.random_noreply_email,
      "Message-ID"                   => "<#{Mail.random_tag}.#{::Socket.gethostname}@#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Article Approval notification", account.id, TRANSACTION))
    # Solution article approvals: recipients are agents; resolve from the article workspace and the
    # approver's accessible portals (no article-author/requester intersection). See multi-portal spec.
    resolved_portal = ::Email::PortalResolver.resolve(
      resolution_type: :task_fulfiller,
      recipient: approval_member,
      workspace: approvable.workspace
    )
    @body = {
      approval_link: "#{WorkspaceStrategies::Helpers::Portal.fetch(:url, resolved_portal)}/a/solutions/articles/#{approvable.id}?approval=1",
      addressed_to: approval_member.name,
      sender: requested_for,
      article_title: approvable.title,
      service_desk_name:  WorkspaceStrategies::Helpers::Portal.fetch(:default_portal)&.name
    }

    message = mail(headers) do |part|
      part.html {
        render "article_approval_notification", formats: [:html]
      }
    end
    message
  end

  def article_approval_member_delegatee(approval)
    return if !(approval.delegatee && approval.delegatee.email)
    article = approval.approvable
    account = approval.account
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    headers = {
      :subject                    => "Article Submitted for Approval",
      :to                         => approval.delegatee.email,
      :from                       => email_config.friendly_email,
      :date                       => Time.now,
      "Reply-to"                  => email_config.random_noreply_email,
      "Message-ID"                => "<#{Mail.random_tag}.#{::Socket.gethostname}@#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"            => "auto-generated",
      "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Article approval member delegatee notification", approval.account.id, TRANSACTION))

    resolved_portal = ::Email::PortalResolver.resolve(
      resolution_type: :task_fulfiller,
      recipient: approval.delegatee,
      workspace: article.workspace
    )
    @body = {
      addressed_to: approval.delegatee.name,
      delegator: approval.member.name,
      approval_link: "#{WorkspaceStrategies::Helpers::Portal.fetch(:url, resolved_portal)}/a/solutions/articles/#{article.id}?approval=1",
      article_title: article.title,
      sender: article.user.name,
      service_desk_name: WorkspaceStrategies::Helpers::Portal.fetch(:default_portal)&.name
    }

    mail(headers) do |part|
      part.html {
        render "notify_article_approval_delegatee", formats: [:html]
      }
    end
  end

  def notify_article_approval_process(approvable)
    user = approvable.user
    account = approvable.account
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    if approvable.approval_approved?
      approval_status = "approved"
      subject = "Your article has been approved"
    else
      approval_status = "rejected"
      subject = "Approvers suggested edits for your article"
    end
    headers = {
      :subject                       => subject,
      :from                          => email_config.friendly_email,
      :to                            => user.email,
      :date                          => Time.now,
      "Reply-to"                     => email_config.random_noreply_email,
      "Message-ID"                   => "<#{Mail.random_tag}.#{::Socket.gethostname}@#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Article Approval Process notification", account.id, TRANSACTION))

    resolved_portal = ::Email::PortalResolver.resolve(
      resolution_type: :task_fulfiller,
      recipient: user,
      workspace: approvable.workspace
    )
    @body = {
      addressed_to: user.name,
      article_link: "#{WorkspaceStrategies::Helpers::Portal.fetch(:url, resolved_portal)}/a/solutions/articles/#{approvable.id}?approval=1",
      service_desk_name: WorkspaceStrategies::Helpers::Portal.fetch(:default_portal)&.name,
      approval_status: approval_status,
      article_title: approvable.title,
      sender: approvable.user.name
    }

    message = mail(headers) do |part|
      part.html {
        render "article_approval_process_notification", formats: [:html]
      }
    end
    message
  end

  def article_review_date_reminder_mail(article)
    user = article.user
    account = article.account
    email_config = account.primary_email_config
    ActionMailer::Base.set_email_config email_config
    headers = {
      :subject                       => "[URGENT] Your solution article has been moved to Draft status",
      :from                          => email_config.friendly_email,
      :to                            => user.email,
      :date                          => Time.now,
      "Reply-to"                     => email_config.random_noreply_email,
      "Message-ID"                   => "<#{Mail.random_tag}.#{::Socket.gethostname}@#{AppConfig['base_domain'][Rails.env]}>",
      "Auto-Submitted"               => "auto-generated",
      "X-Auto-Response-Suppress"     => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Article Review Date Notification", account.id, TRANSACTION))
    resolved_portal = ::Email::PortalResolver.resolve(
      resolution_type: :task_fulfiller,
      recipient: user,
      workspace: article.workspace
    )
    @body = {
      addressed_to: user.name,
      article_link: "#{WorkspaceStrategies::Helpers::Portal.fetch(:url, resolved_portal)}/a/solutions/articles/#{article.id}?review=1",
      service_desk_name: WorkspaceStrategies::Helpers::Portal.fetch(:default_portal)&.name,
      title: article.title
    }
    message = mail(headers) do |part|
      part.html {
        render "article_review_date_notification", formats: [:html]
      }
    end
    message
  end

  def portal_access_mail(account, params)
    headers = {
        :subject                    => params[:subject].html_safe,
        :to                         => params[:to_emails],
        :from                       => params[:from_email],
        :date                       => Time.zone.now,
        "Reply-to"                  => params[:from_email],
        "Auto-Submitted"            => "auto-generated",
        "X-Auto-Response-Suppress"  => "DR, RN, OOF, AutoReply"
    }
    @body = params[:body].html_safe
    headers.merge!(make_header("Email notification", account.id))

    mail(headers) do |part|
      part.html do
        render "email_notification", formats: [:html]
      end
    end
  end

  # accessed outside as well. can't be a private function.
  def self.get_recipients(mod, recipients, receips = nil)
    to_emails = receips.blank? ? parse_email_list(Array(recipients)) : parse_email_list(Array(receips))
    smtp_emails = receips.blank? ?  to_emails : parse_email_list(Array(recipients))
    if mod.account.features_included?(:dynamic_content)
      db_users = mod.account.users.where(:email => smtp_emails).select("id, language, email, helpdesk_agent") if smtp_emails.present?
      non_db_users_email = to_emails - db_users.map(&:email) if smtp_emails.present?
      [to_emails, db_users.to_a, non_db_users_email]
    else
      [to_emails, [], to_emails]
    end
  end


  def self.parse_email_list(emails)
    emails.map { |email| parse_email(email)[:email] }
  end

  def self.contract_renewal_notification(contract, notification_template)
    to_emails = contract.to_emails
    return if to_emails.blank?
    to_emails, db_users, non_db_users_email = get_recipients(contract, to_emails)
    db_users.group_by(&:language).each do |_language, users|
      recipients = users.map(&:email)
      deliver_contract_notification(notification_template, contract, recipients, to_emails, users.first)
    end
    deliver_contract_notification(notification_template, contract, non_db_users_email, to_emails) and return if non_db_users_email.present?
  end

  # A simple method to send email with only the subject, content, from email and the list of recipient email addresses
  def send_email_for_freshrelease(params)
    ActionMailer::Base.set_email_config(Account.current.primary_email_config)
    headers = {
      :subject                        => params[:subject].html_safe,
      :to                             => params[:recipients],
      :from                           => params[:from_email],
      :date                           => Time.now,
      "Reply-to"                      => params[:from_email],
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Email notification", Account.current.id))
    @body = params[:content].html_safe

    params[:attachments].each do |attachment|
      attachments[attachment['file_name']] = {
        mime_type: attachment['mime_type'],
        content: CloudAdapter::Storage.read(attachment['s3_path'], S3_CONFIG[:temp_bucket])
      }
    end

    mail(headers) do |format|
      format.html do
        render "freshrelease_email_notification", formats: [:html]
      end
    end
  end

  def self.fetch_approval_placeholder_data?(approvable)
    Account.current.approvals_writes_to_service? && Itil::Approval::ITIL_APPROVABLES.include?(approvable.class.name)
  end

  def self.approval_placeholder_data(approval: nil, fields: [], subject: '', content: '')
    return approval if approval.nil?
    field_list = collect_required_fields(fields, subject, content)
    params = {
      template_fields: field_list,
      scopes: [
        {
          name: 'by_product_id_or_id',
          arguments: {
            'id' => approval.id
          }
        }
      ]
    }
    data = ::Approval::ApprovalActionService.call(params: params, action: :approval_placeholder_data)
    ::Approval::Record::Base.call(response: data.response[:approval], placeholders: data.response[:placeholders]) if data.success?
  end

  private

   def return_template(e_notification, mod, user)
    if e_notification.notification_type == Itil::EmailNotification::CC_NOTE_ADDED_TO_CHANGES
      template = :get_requester_template
    elsif e_notification.notification_type == Itil::EmailNotification:: NOTE_ADDED_NOTIFICATION_FOR_CHANGES
      template = (!user || (user.helpdesk_agent && mod.requester_id != user.id)) ? :get_template : :get_requester_template
    else
      template = (mod.is_a?(Itil::Change) && !user.nil?) ? (user.helpdesk_agent ? :get_template : :get_requester_template) : :get_template
    end
    return template
  end

  def configure_email_config(mod,from=nil)
    email_config = from.present? ? from : get_email_config(mod)
    ActionMailer::Base.set_email_config email_config
    email_config.friendly_email
  end

  def notification_subject(e_notification,module_name,mod)
    a_s_template = Liquid::TemplateWrapper.parse(e_notification.agent_subject_template)
    subject = a_s_template.render("#{module_name}" => mod).html_safe
  end

  def approval_status_content(approval, access_to_approval, user, remark_present)
    return Helpdesk::TicketNotifierHelper::USER_ACTION_REMARK_REQUIRED_KEY unless remark_present
    return 'no_access' unless access_to_approval
    return 'cancelled' if approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
    return rejected_or_approved_status(approval, Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval.approval_status].to_s, user) if [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]].include?(approval.approval_status)
    return peer_responded_approval_status(approval)
  end

  # :nocov:
  def peer_responded_approval_status(approval)
    type = Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY[approval.approval_type].to_sym
    return 'already_approved' if type.eql?(:anyone)

    nth_level_status = Account.current.approvals_writes_to_service? ? approval.nth_level_approval_status : approval.get_nth_level_approval_status(approval.approvable, approval.level_id) if type.eql?(:majority) || type.eql?(:first_responder)
    (nth_level_status && nth_level_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])) ? 'already_approved' : 'already_rejected'
  end
  # :nocov:

  def rejected_or_approved_status(approval, status, user)
    return (approval.member_id == user.id) ? "#{status}_by_you" : "already_#{status}" if !approval.remark[0][3]
    (user.id != approval.remark[0][3][:delegatee_id]) ? "already_#{status}" : "#{status}_by_you"
  end

  def self.get_template(e_notification, user)
    subject, a_template = e_notification.get_agent_template(user)
    [Liquid::TemplateWrapper.parse(subject), Liquid::TemplateWrapper.parse(a_template)]
  end

  def self.get_requester_template(e_notification, user)
    subject, a_template = e_notification.get_requester_template(user)
    [Liquid::TemplateWrapper.parse(subject), Liquid::TemplateWrapper.parse(a_template)]
  end

  # rubocop:disable Cop/CopDisableFinder, Style/HashSyntax
  def self.get_user_template(mod, e_notification, recipients, email_body, attachments = [], user_obj = false, receips = [], template = "agent".freeze, requester_for_notification: nil, workspace_for_notification: nil)
    with_liquid_escape(mod) do
      to_emails, db_users = resolve_user_template_recipients(mod, recipients, receips, user_obj)
      return if to_emails.blank?

      email_body['service_desk_name'] = mod.account.portal_name
      log_user_template_context(template, requester_for_notification, workspace_for_notification, e_notification)
      template_metadata = resolve_template_metadata_for_user_template(
        mod,
        template,
        recipients,
        user_obj,
        requester_for_notification,
        workspace_for_notification,
        email_body
      )
      params_hash = { :mod => mod,
                      :recipients => to_emails,
                      :attachment => attachments
                      }
      if mod.account.features_included?(:dynamic_content)
        db_users.group_by(&:language).each do |language, users|
          subject, content = e_notification.send("get_#{template}_template", users.first)
          a_template = Liquid::TemplateWrapper.parse(content)
          a_s_template = Liquid::TemplateWrapper.parse(subject)
          params_hash[:orig_content] = content
          liquid_locale = language.presence || mod.account.language.presence || I18n.default_locale
          I18n.with_locale(liquid_locale) do
            params_hash[:subject] = a_s_template.render(email_body, **template_metadata).html_safe
            params_hash[:email_body] = a_template.render(email_body, **template_metadata).html_safe
          end
          params_hash[:smtp_envelope_to] = users.map(&:email)
          email_notification(params_hash).deliver_custom
        end
        # hack for delayed jobs to not try and trigger an email
        return nil
      else
        template_user = (user_obj && recipients.present?) ? recipients.first : nil
        subject, content = e_notification.send("get_#{template}_template", template_user)
        a_template = Liquid::TemplateWrapper.parse(content)
        a_s_template = Liquid::TemplateWrapper.parse(subject)
        params_hash[:orig_content] = content
        liquid_locale = template_user&.language.presence || mod.account.language.presence || I18n.default_locale
        I18n.with_locale(liquid_locale) do
          params_hash[:subject] = a_s_template.render(email_body, **template_metadata).html_safe
          params_hash[:email_body] = a_template.render(email_body, **template_metadata).html_safe
        end
        params_hash[:smtp_envelope_to] = envelope_emails_for_user_template(recipients, user_obj)
        email_notification(params_hash).deliver_custom and return
      end
    end
  end

  # Mutates +email_body+ when journey / journey-task metadata applies; returns Liquid template metadata hash.
  def self.agent_notification_template_metadata!(mod, email_body, recipient_user)
    if mod.is_a?(Journey) || (mod.is_a?(Itil::ItTask) && mod.journey_task?)
      email_body['service_desk_name_source'] = { entity: mod, recipient: recipient_user }
      template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        recipient_user,
        workspace: get_template_workspace(mod),
        resolution_type: :agent
      )
      apply_resolved_portal_service_desk_name!(email_body, template_metadata)
      template_metadata
    elsif [Itil::ItTask, Helpdesk::Ticket].any? { |k| mod.is_a?(k) }
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', recipient_user)
    else
      {}
    end
  end

  def self.get_template_workspace(mod)
    if mod.is_a?(Itil::ItTask) && mod.journey_task?
      mod.taskable.workspace
    else
      mod.try(:workspace)
    end
  end

  private_class_method :get_template_workspace

  private_class_method :agent_notification_template_metadata!

  # rubocop:enable Cop/CopDisableFinder, Style/HashSyntax, Lint/UnusedBlockArgument
  private_class_method :get_user_template

  def self.resolve_user_template_recipients(mod, recipients, receips, user_obj)
    if user_obj # if user_obj is true then recipients will be an array of user objects.
      to_emails = receips.blank? ? recipients.map(&:email) : receips.map(&:email)
      db_users = recipients
    else
      to_emails, db_users = get_recipients(mod, recipients, receips)
    end
    [to_emails, db_users]
  end
  private_class_method :resolve_user_template_recipients

  def self.log_user_template_context(template, requester_for_notification, workspace_for_notification, e_notification)
    Rails.logger.info("template: #{template}, requester_for_notification: #{requester_for_notification&.id}, workspace_for_notification: #{workspace_for_notification.try(:display_id)}, e_notification: #{e_notification.try(:notification_type)}")
  end
  private_class_method :log_user_template_context

  def self.envelope_emails_for_user_template(recipients, user_obj)
    user_obj ? recipients.map(&:email) : recipients
  end
  private_class_method :envelope_emails_for_user_template

  def self.resolve_template_metadata_for_user_template(mod, template, recipients, user_obj, requester_for_notification, workspace_for_notification, email_body)
    if multi_portal_requester_template?(template)
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        nil,
        resolution_type: :requester,
        requester: requester_for_notification || mod.try(:requester),
        workspace: workspace_for_notification || mod.try(:workspace),
        source_portal: mod.try(:source_portal) # picking up source portal of module and not association's source portal
      )
    elsif agent_template_for_specified_workspace?(template, workspace_for_notification)
      WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
        'resolve_template_metadata',
        nil,
        resolution_type: :workspace,
        workspace: workspace_for_notification
      )
    elsif default_agent_template_for_module?(mod, template)
      recipient_user = user_obj ? recipients.first : Account.current.technicians.find_by(email: recipients.first)
      agent_notification_template_metadata!(mod, email_body, recipient_user)
    else
      {}
    end
  end
  def self.multi_portal_requester_template?(template)
    template == 'requester' && Account.current.multiple_portals_itsm_enabled?
  end
  private_class_method :multi_portal_requester_template?

  def self.agent_template_for_specified_workspace?(template, workspace_for_notification)
    template == 'agent' && workspace_for_notification.present? && Account.current.multiple_portals_itsm_enabled?
  end
  private_class_method :agent_template_for_specified_workspace?

  def self.default_agent_template_for_module?(mod, template)
    template == 'agent' && (mod.is_a?(Itil::ItTask) || mod.is_a?(Helpdesk::Ticket) || mod.is_a?(Journey))
  end

  private_class_method :default_agent_template_for_module?

  def self.get_notification(mod, notification_type, global_ws_template = false)
    context = global_ws_template ? Account.current.global_workspace_from_cache : mod.try(:workspace)
    context.email_notifications.find_by(notification_type: notification_type)
  end

  def self.demodulize_model_name mod
    model_name = mod.class.name.demodulize.chomp('Cause').downcase
    return "incident" if model_name.eql?('ticket')
    return "task" if model_name.eql?('ittask')
    return "journey" if model_name.eql?('journey')
    model_name
  end

  def self.construc_email_body(mod, comment, association = nil, notify_hash = {})
    email_body = { "#{demodulize_model_name(mod)}" => mod, 'comment' => comment }
    email_body['approval'] = mod.get_final_approval if mod.respond_to?(:approvals)
    email_body['taskable'] = mod.taskable if mod.is_a?(Itil::ItTask)
    email_body["#{notify_hash[:associated_to]}"] = association if notify_hash.has_key?(:associated_to)
    email_body["#{notify_hash[:association_type]}"] = association if notify_hash.has_key?(:association_type)
    email_body
  end

  def handle_planning_attachments(mod, content)
    attachments = []
    mod.account.change_planning_fields_from_cache.each do |f|
      name = f.is_default_field? ? f.name : f.name[0..f.name.rindex('_')-1]
      attachments.concat(mod.safe_send(f.name).attachments.to_a) if content.match("{{change.#{name}}}") && mod.safe_send(f.name)
    end
    attachments
  end

  def get_email_config(mod)
    case mod
    when Itil::Announcement
      mod.workspace.global_or_local_primary_email_config
    when Itil::ItTask
      mod.taskable.reply_email_config
    when Itil::Approval, ::Approval::Record::Base
      mod.approvable.reply_email_config
    when Helpdesk::Ticket, Itil::Problem, Itil::Change, Itil::Release
      mod.reply_email_config
    when Journey, JourneyRequestActivity
      mod.reply_email_config
    else
      context = mod.try(:workspace) || mod.account
      context.primary_email_config
    end
  end

  def formatted_subject(item)
    "Re: #{encoded_module_id(item)} #{item.subject}"
  end

  def self.assign_ticket_id_and_notification_type(params, approvable, notification_type)
    return unless approvable.is_a?(Helpdesk::Ticket)
    params[:ticket_display_id] = approvable.display_id
    params[:notification_type] = notification_type
  end

  def encoded_module_id(item)
    "[#{item.account.ticket_id_delimiter}#{item.human_display_id}]" unless item.account.features_included?(:id_less_tickets)
  end

  def self.collect_required_fields(fields, content, subject)
    constraints = Set.new(fields.map { |field| APPROVAL_TEMPLATE_DATA[field] })
    APPROVAL_TEMPLATE_DATA.each do |key, value|
      constraints << value if content&.include?(key) || subject&.include?(key)
    end
    constraints.to_a.compact
  end

  def self.approvable_attachments(approvable)
    return approvable.attachment_list({ attachments: true, item_attachments: true }) if approvable.is_a?(Helpdesk::Ticket)
    approvable.attachments
  end

  def self.construct_email_body(mod)
    { "#{demodulize_model_name(mod)}" => mod,
    'service_desk_name' =>  Account.current.portal_name }
  end

  def self.approval_liquid_template_metadata(record, recipient:, resolution_type:)
    resolve_opts = case record
    when ::Pom::PurchaseOrder
      { workspace: record.workspace, entity: record }
    when ::Cmdb::ContractRenewal
      { workspace: record.contract.workspace, entity: record }
    when ::Helpdesk::Ticket, ::Itil::Change
      {
        workspace: record.workspace,
        source_portal: record.try(:source_portal),
        entity: record,
        requester: record.requester
      }
    end
    return {} if resolve_opts.nil?

    ::WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
      'resolve_template_metadata',
      recipient,
      resolution_type: resolution_type,
      **resolve_opts
    )
  end
  def self.journey_notification_workspace(mod)
    return journey_request_activity_notification_workspace(mod) if mod.is_a?(JourneyRequestActivity)
    return mod.taskable&.workspace if mod.is_a?(Itil::ItTask) && mod.journey_task?
    mod.workspace if mod.is_a?(Journey)
  end

  def self.journey_request_activity_notification_workspace(mod)
    mod.workspace.presence || mod.journey&.workspace
  end
  private_class_method :journey_request_activity_notification_workspace

  # Multi-portal ITSM: +resolve_template_metadata+ puts +resolved_portal+ in registers; use its +name+ for
  # +{{service_desk_name}}+ instead of +itsm_service_desk_name+ (account default). Skips when no portal in metadata.
  def self.apply_resolved_portal_service_desk_name!(email_body, template_metadata)
    registers = template_metadata[:registers] || {}
    resolved_portal = registers[:resolved_portal]
    return if resolved_portal.blank?

    email_body.delete('service_desk_name_source')
    email_body['service_desk_name'] = resolved_portal.name.presence || Account.current.portal_name
  end
  private_class_method :apply_resolved_portal_service_desk_name!

  def self.notification_requester(mod)
    case mod
    when Itil::ItTask
      mod.taskable.requester
    else
      mod.requester
    end
  end

  # Multi-portal ITSM: non-default template appends HTML using +{{approval_link}}+ (not approval drops).
  def self.approval_public_url(approval, template_metadata)
    return approval.public_url unless Account.current.multiple_portals_itsm_enabled?
    host, protocol = approval_url_host_protocol(template_metadata)
    return approval.public_url if host.blank?

    if approval.is_a?(::Approval::Record::Base)
      approval.public_url(host, protocol)
    else
      approval.public_url(false, host, protocol)
    end
  end
  private_class_method :approval_public_url

  def self.approval_url_host_protocol(template_metadata)
    registers = template_metadata[:registers] || {}
    registers = registers.symbolize_keys if registers.respond_to?(:symbolize_keys)
    rp = registers[:resolved_portal]
    host = rp&.host || registers[:recipient_host].presence
    protocol = rp&.url_protocol || registers[:host_protocol]
    [host, protocol]
  end
  private_class_method :approval_url_host_protocol

  def self.get_task_email_config(mod)
    case mod
    when Itil::ItTask
      mod.taskable.reply_email_config
    else
      mod.reply_email_config
    end
  end
  private_class_method :get_task_email_config

  # Multi-portal ITSM: same portal / host resolution as +send_journey_notification+ for activity approvals.
  # Activity approval recipients are task-fulfiller context (aligned with JOURNEY_STAKEHOLDER_NOTIFICATIONS / :task_fulfiller).
  def self.approval_resolve_template_metadata(approval, recipient_user)
    return {} unless Account.current.multiple_portals_itsm_enabled?
    return approval_liquid_template_metadata(approval.approvable, recipient: approval.member, resolution_type: :task_fulfiller) unless approval.approvable.is_a?(JourneyRequestActivity)

    WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
      'resolve_template_metadata',
      recipient_user,
      workspace: approval.approvable.try(:workspace),
      resolution_type: :task_fulfiller,
      requester: notification_requester(approval.approvable),
    )
  end
  private_class_method :approval_resolve_template_metadata

  def self.with_liquid_escape(mod)
    begin
      return yield unless mod.is_a?(Helpdesk::Ticket)
      escape_liquid_attributes_prev_val = mod.escape_liquid_attributes
      mod.escape_liquid_attributes = true if Account.current&.itsm_ticket_subject_html_sanitize?
      yield
    ensure
      mod.escape_liquid_attributes = escape_liquid_attributes_prev_val if mod.is_a?(Helpdesk::Ticket)
    end
  end

  def self.with_mail_locale(user = nil, &block)
    mailing_locale = user&.language.presence || Portal.current&.language.presence || Account.current&.language.presence || I18n.default_locale
    I18n.with_locale(mailing_locale, &block)
  end
end
