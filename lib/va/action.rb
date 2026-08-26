module Va::Action

  include Va::Webhook::Util
  include Va::Webhook::Trigger
  include ParserUtil
  # include WhiteListHelper
  include Va::ScenarioAutomationActions
  include Itil::Action
  include Helpdesk::TagMethods
  include Itil::ApprovalHelperMethods
  include Va::EmailHelperMethods
  include FreshreleaseConfig
  include Workflow::WorkflowHelperUtil
  EVENT_PERFORMER = -2
  ASSIGNED_AGENT = ASSIGNED_GROUP = DEPARTMENT_HEAD = 0
  REPORTING_MANAGER = -3
  IMPACTED_SERVICES_OWNERS = -10
  TKT_CC_USERS = -4
  REPLY_CC_USERS = -8 # cced list during last reply
  ALL_CC_USERS = -9 # email cced list across communication during ticket.
  CC_MAPPING = {TKT_CC_USERS => :tkt_cc, REPLY_CC_USERS => :reply_cc, ALL_CC_USERS => :cc_emails}
  REQUESTER = -5
  OWNER = -6
  PARENT_DUE_BY = -7
  ASSIGNEE_OF_TASKS = -11
  APPROVERS = -12
  REQUESTED_FOR = -13
  SOFTWARE_USER = -14
  USER_TYPES = %w(owner requester)
  DUE_BY_METHOD = { ticket: 'due_by', problem: 'due_by', change: 'planned_end_date', release: 'planned_end_date' }.freeze
  WATCHER_USER_SELECT = %I(id email name string_uc02)
  EXTERNAL_EMAILS_LIMIT = 25
  DYNAMIC_TASK_VALUE = '0'

  def self.included(base)
    base.extend Va::ScenarioAutomationActions::ClassMethods
    base.alias_method :add_activity_without_itil, :add_activity
    base.alias_method :add_activity, :add_activity_with_itil
    base.alias_method :evaluate_setter_block?, :evaluate_setter_block_with_itil?
    base.alias_method :handle_custom_exception_without_itil, :handle_custom_exception
    base.alias_method :handle_custom_exception, :handle_custom_exception_with_itil
  end

  def group_id(act_on)
    group = WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: act_on.workspace).call.find_by(id: value.to_i)

    if group || value.empty?
      act_on.responder = nil if invalid_agent_group_combination(act_on,act_on.responder.try(:id),value)
      act_on.group = group
      add_activity(I18n.t('automations.actions_list.activity_default', key: :group, value: group&.name ))
    else
      add_activity("<b>Unable to set the group, consider updating this scenario if the group has been deleted recently.</b>")
    end
  end

  def responder_out_of_scope?(responder, act_on)
    (Account.current.er_wf_set_resp? && responder) || (return false)

    acc = Account.current
    scp = WorkspaceStrategies::Scoper::Base.new(mod: :agents_from_cache, workspace: act_on.workspace, runtime_scope: WorkspaceStrategies::Helpers::Agent.fetch(:wf_responder_id_scope))

    scp_resp = scp.call.detect { |resp| resp.user_id == responder.id }
    scp_resp ||= begin
      k = MemcacheKeys.key(:agents, acc.id)
      MemcacheKeys.delete_from_cache(k)
      acc.instance_variable_defined?('@agents_from_cache') && acc.remove_instance_variable('@agents_from_cache')

      act_on.workspace.try(:clear_workspace_agents_from_cache)

      scp.call.detect { |resp| resp.user_id == responder.id }
    end

    scp_resp && (return false)

    ctx = {
      is_global: scp.safe_send(:global?),
      is_local: scp.safe_send(:local?),
      responder_id: responder.id,
      workspace_id: act_on.workspace.try(:display_id),
    }
    ::Utils::TaggedLogger.info("skipping agent assignment as the agent was not part of the workspace | ctx = #{ctx}")
    true
  end

  def responder_id(act_on)
    r_id = value.to_i
    responder = (r_id == EVENT_PERFORMER) ? (doer.agent? ? doer : nil) : act_on.account.technicians.find_by(id: r_id)
    responder = single_user_lookup(act_on) if service_request_lookup?(act_on)
    responder = single_user_ticket_lookup(act_on) if lookup_data?(act_on)
    if responder || value.empty?

      skip_action = responder_out_of_scope?(responder, act_on)
      skip_action && return

      responder = nil if invalid_agent_group_combination(act_on,responder.try(:id),act_on.group_id)
      act_on.responder = responder
      add_activity(I18n.t('automations.actions_list.activity_default', key: :agent, value: responder.try(:name) ))
    else
      add_activity("<b>Unable to set the agent, consider updating this scenario if the agent has been deleted recently.</b>")
    end
  end
  alias owner_id responder_id

  def workspace_id(act_on)
    workspace = act_on.account.workspaces.visible.find_by(display_id: value)
    if workspace
      act_on.workspace_id = workspace.display_id
      act_on.safe_send(:set_ticket_type) if act_on.is_a?(Helpdesk::Ticket)
      add_activity(I18n.t('automations.actions_list.activity_default', key: :workspace, value: workspace.name ))
    else
      add_activity("<b>#{I18n.t('automations.actions_list.assign_workspace_error')}</b>")
    end
  end

  def add_comment(act_on)
    svex = !!RequestStore.store[:supervisor_execution]
    flag_enabled = Account.current.er_sv_add_note? || Account.current.er_wf_qw_msp?
    svex && (flag_enabled || return)

    note = act_on.notes.build()
    note.build_note_body
    note.note_body.body_html = substitute_placeholders(act_on, :comment, act_hash)
    note.account_id = act_on.account_id
    note.user = User.current
    svex && (note.user = Account.current.system_user_from_cache)
    note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"]
    note.incoming = false
    note.private = "true".eql?(act_hash[:private])
    add_system_changes(note, act_on)
    note.scenario_automation = true
    svex && (note.skip_automation = true)
    note.save_note!
    add_activity(note.private ? "Added a <b>private note</b>" : "Added a <b>note</b>")
    self.external_attr[:rule].set_action_change(:add_comment,{
      id: note.id,
      private: note.private ? 1 : 0
    }) if self.external_attr[:rule]
  end

  def add_itil_watcher(act_on)
    watcher_value = get_watchers(value)
    watcher_agents = []
    watcher_agents.concat(Account.current.technicians.where(id: watcher_value - act_on.watchers.map(&:user_id)).select([:id, :name]))
    watcher_agents.uniq.each do |user|
      watcher = act_on.watchers.build(user_id: user.id)
      watcher.system_changes = true
      watcher.save
      Itil::WatcherNotifier.notify_new_watcher(act_on, watcher, 'automations rule', EmailHelper::SYSTEM).deliver_custom
      external_attr[:rule].set_action_change(:add_watcher, {
        id: watcher.user.id,
        name: watcher.user.name
      })
    end
  end

  def add_watcher(act_on)
    watchers = []
    watcher_agents = []
    watcher_value = get_watchers(value)
    handle_lookup_data(act_on, watcher_value) if lookup_data?(act_on)
    watcher_agents.push(act_on.major_ticket.try(:owner)) if watcher_value.delete(Va::Action::ASSIGNED_AGENT).present? and act_on.major_ticket.try(:responder_id)
    watcher_agents.concat(Account.current.technicians.where(id: watcher_value - act_on.subscriptions.map(&:user_id))
      .select("id, email, name, #{User.last_name}"))
    lookup_user_data = user_lookup_data(act_on, WATCHER_USER_SELECT, watcher_value) if service_request_lookup?(act_on)
    watcher_agents.concat(lookup_user_data) if lookup_user_data.present?
    watcher_agents.uniq.each do |watcher|
      subscription = act_on.subscriptions.build(:user_id => watcher.id)
      subscription.system_changes = true
      if subscription.save
        watchers.push watcher.name
        if User.current
          Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_new_watcher, act_on, subscription, "automations rule", EmailHelper::SYSTEM)
        else
          Helpdesk::WatcherNotifier.notify_new_watcher(act_on, subscription, "automations rule", EmailHelper::SYSTEM).deliver_custom
        end
        self.external_attr[:rule].set_action_change(:add_watcher,{
          id: subscription.user.id,
          name: subscription.user.name
        }) if self.external_attr[:rule]
      end
    end
    add_activity("#{I18n.t('automations.activity.added_watcher(s)')} - <b>#{watchers.to_sentence}</b>") if watchers.present?
  end

  def share_ticket_with(act_on)
    sharer_value = get_watchers(value)
    sharer_value = get_lookup_fields_and_additional_users(act_on, sharer_value)
    sharers = share_ticket_with_users(sharer_value, act_on)
    add_cc_info(sharer_value, act_on) if Account.current.itsm_add_cc_share_wf? # To clean-up this flag, refer FS-246902.
    add_activity("#{I18n.t('automations.activity.added_sharer(s)')} - <b>#{sharers.to_sentence}</b>") if sharers.present?
  end

  def share_ticket_with_users(sharers, act_on)
    added_sharers = []
    Account.current.users.where(id: sharers.uniq - act_on.sharer_subscriptions.map(&:user_id)).find_each do |sharer|
      unless Account.current.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace]
        next unless restricted_entity_access(sharer, act_on)
      end
      subscription = act_on.sharer_subscriptions.build(user_id: sharer.id)
      subscription.system_changes = true
      if subscription.save
        Helpdesk::TicketNotifier.send_with_sidekiq(:send_sharer_email, ticket_id: act_on.id, user_id: Account.current.system_user_from_cache.id, shared_user_ids: [sharer.id] )
        added_sharers.push sharer.name
        external_attr[:rule].set_action_change(:share_ticket_with, {
          id: subscription.user.id,
          name: subscription.user.name
        }) if external_attr[:rule]
      end
    end
    added_sharers
  end

  def restricted_entity_access(user, act_on)
    return false if !user.agent? && act_on.workspace.restricted?
    user.ticket_group_access?(act_on) && user.object_workspace_access?(act_on)
  end

  def add_cc_info(sharers, ticket)
    user_emails = ticket.shared_users.where(id: sharers).map(&:email)
    Ticket::AddCcEmail.new(user_emails, ticket, [:cc_emails, :reply_cc]).call
  end

  def add_tag(act_on)
    return if value.blank?
    tag_list = value.is_a?(String) ? value.split(',') : Array(value)
    add_tag_list = tag_list.map { |tag| RailsFullSanitizer.sanitize(tag.strip) }
    result = update_tags(add_tag_list, false, act_on)
    act_on.process_tag_model_changes(result)
    add_activity("Assigned the tag(s) [<b>#{result[:tags_added].join(', ')}</b>]")
    self.external_attr[:rule].set_action_change(:add_tag,result[:tags_added]) if self.external_attr[:rule]
  end

  def remove_tag(act_on)
    tag_list = []
    tag_list << value
    tag_list.flatten!
    result = {tags_removed: remove_ticket_tags(tag_list, act_on)}
    act_on.process_tag_model_changes(result)
    add_activity("#{I18n.t('automations.activity.removed_tags')}  [<b>#{result[:tags_removed].to_sentence}</b>]")
    @external_attr[:rule].set_action_change(:remove_tag, result[:tags_removed]) if @external_attr[:rule]
  end

  def add_a_cc(act_on)
    cc_email_values = []
    current_account = Account.current || act_on.account
    if current_account.er_wf_cc_to?
      cc_email_values = collect_cc_emails(current_account, act_on, act_hash)
    else
      # For backward compatibility, we are using the old logic to collect cc emails.
      # Once flag is enabled, value key will be replaced with external_emails key to support the new format
      email = value.presence || (act_hash.key?(:external_emails) && act_hash[:external_emails])
      return if email.blank?
      cc_email_values << email.to_s.downcase.strip
    end

    return if cc_email_values.empty?
    update_and_send_cc_emails(act_on, cc_email_values)
  rescue => e
    NewRelic::Agent.notice_error(Workflow::Exceptions::Action::SendEmailException.new("Error while sending cc emails | act_em: - #{e.message} | act_ec: - #{e.class}"))
    Rails.logger.error("Exception occured in sending cc emails:: #{e.backtrace}, inspect:: #{e.inspect}")
    false
  end

  def send_email_to_requester(act_on)
    if act_on.requester_has_email?
      from = find_from_email(act_hash[:email_from], act_on) if act_hash[:email_from]
      # act_on.account.make_current #Do we need this??
      Helpdesk::TicketNotifier.email_to_requester(act_on,
                                                  substitute_placeholders_for_requester(act_on, :email_body, act_hash),
                                                  substitute_placeholders_for_requester(act_on, :email_subject, act_hash),
                                                  from, include_attachment(act_hash, act_on)).deliver_custom
      add_activity("Sent an email to the requester")
      self.external_attr[:rule].set_action_change(:send_email_to_requester, {
          id: act_on.requester.id,
          name: act_on.requester.name
      }) if self.external_attr[:rule]
    end
  end

  def send_email_to_group(act_on)
    group = get_group(act_on)
    return unless group.present?
    from = find_from_email(act_hash[:email_from], act_on) if act_hash[:email_from]
    all_agent_emails = group.observer_notification_enabled? ? group.agents.pluck(:email) : group.assignable_agent_groups.joins(:user).pluck(:email)
    if all_agent_emails.present?
      EmailHelper.batch_emails(all_agent_emails) do |batch_receipients|
       send_internal_email(act_on, batch_receipients, all_agent_emails, from)
      end
      add_activity("Sent an email to the group <b>#{group.name}</b>")
      self.external_attr[:rule].set_action_change(:send_email_to_group,{
          id: group.id,
          name: group.name
      }) if self.external_attr[:rule]
    end
  end

  def send_email_to_agent(act_on)
    agent = get_agent(act_on)
    from = find_from_email(act_hash[:email_from], act_on) if act_hash[:email_from]
    if agent
      send_internal_email(act_on, agent.email, nil, from)
      add_activity("Sent an email to the agent <b>#{agent}</b>")
      self.external_attr[:rule].set_action_change(:send_email_to_agent,{
          id: agent.id,
          name: agent.name
      }) if self.external_attr[:rule]
    end
  end

  def delete_ticket(act_on)
    act_on.deleted = true
    add_activity("Deleted the ticket <b>#{act_on} </b>")
  end

  def mark_as_spam(act_on)
    act_on.spam = true
    add_activity("Marked the ticket <b>#{act_on} </b> as spam")
  end

  def remove_software_associations(act_on)
    SidekiqWorker.enqueue(Cmdb::ApplicationInstallationsDestroyWorker, { config_item_id: act_on.id })
  end

  def skip_notification(act_on)
    act_on.skip_notification = true
  end

  def set_nested_fields(act_on)
    assign_custom_field(act_on, @act_hash[:category_name], @act_hash[:value])
    # to restrict central push for archived ticket nested fields
    return if act_on.is_a?(Helpdesk::Ticket) && (!act_on.respond_to?(@act_hash[:category_name]) || !act_on.safe_send(@act_hash[:category_name]).to_s.eql?(@act_hash[:value]))
    @act_hash[:nested_rules].each do |field|
      assign_custom_field act_on, field[:name], field[:value]
    end
  end

  def set_custom_fields(task)
    @act_hash[:custom_field].each do |key, val|
      assign_custom_field task, key, val
    end
  end

  #itil related methods
  def approval_type(act_on, type_val=nil)
    approval_type = (!type_val.nil? ? type_val : value).to_i
    @current_level_approval = act_on.approval_level
    level_id = triggerable_approval_level(act_on)

    #handling this way as approval_type changes the updated_at value of the approved approvals and peer responsed approvals show wrong approved time
    act_on.approvals.each do |app|
      if app.level_id == level_id
        if app.new_record?
          app.approval_type = approval_type
          # Adding a thread variable, so that model changes are pushed to search service only during workflow execution in change#set_approval_Status
          Thread.current[:is_workflow_triggered_approval] = true
          # avoid saving here for issues related to central push on change
          # due to inverse_of relationships
          # app.save!
        else
          app.update_column(:approval_type, approval_type) and add_system_changes(app, act_on) and app.push_to_central if app.approval_type != approval_type
          new_status = approvable_approval_status(act_on)
          act_on.set_approval_status(new_status, app) if new_status != act_on.approval_status
        end
      end
    end

    external_attr[:rule].set_action_change(:send_approval_mail, { approval_type: approval_type }) if external_attr[:rule] && act_on.is_a?(Itil::Change)
    @current_level_approval = nil
  end

  # The following code will be removed when approvals_writes_to_service flag clean up is done
  def update_approval_status(act_on, level_id = nil)
    new_approval_created = false
    act_on.approvals.each do |app|
      new_approval_created = true if app.new_record? && app.level_id == level_id
    end
    return unless new_approval_created
    entity = act_on.is_a?(Helpdesk::Ticket) ? act_on.itil_ticket : act_on
    approval_status = approvable_approval_status(act_on)
    # Ideally approval status should be either Approved (if EOB and Auto approval enabled) or Requested for approvals created via workflows.
    Rails.logger.info("Setting approval status in memory. Approval status: #{Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval_status].to_s}")
    entity.approval_status = approval_status
  end

  def department_id(act_on)
    d_id = value.to_i
    department = act_on.account.departments.find_by(id: d_id)
    content = act_on.account.features_included?(:msp_plugin) ? :company : :department
    if department || value.empty?
      act_on.department = department
      add_activity(I18n.t('automations.actions_list.activity_default', key: content, value: department.name ))
    else
      add_activity("<b>Unable to set the #{content}, consider updating this scenario if the #{content} has been deleted recently.</b>")
    end
  end

  def due_in(act_on)
    return unless act_on.is_a?(Itil::ItTask)
    due_in_value = @act_hash[:value].to_i
    if due_in_value.eql?(PARENT_DUE_BY)
      parent = act_on.taskable_type.demodulize.downcase.to_sym
      act_on.due_date = act_on.taskable.send(DUE_BY_METHOD[parent])
    else
      act_on.due_date = Time.zone.now + due_in_value
    end
    act_on.manual_ola = true if act_on.ola_policy.present?
  end

  def add_task(act_on)
    task_params = construct_add_task_params(act_on)
    system_changes = system_changes_for_task(act_on)
    options = {system_changes: system_changes}
    begin
      result = Task::TaskActionService.call(task_params: task_params, parent_obj: act_on, action: :create, options: options, skip_validation: true)
      raise Workflow::Exceptions::Action::TaskCreationError.new('Failed to add task') unless result.success
      task = result.item
      add_activity("Added a <b>Task</b>")
      task_changes = {
       id: task.id,
       display_id: task.human_display_id,
       title: task.title,
       status: task.status_name,
       due_date: task.due_date.to_s,
       notify_before: task.notify_before
      }
      task_changes[:stack_rank] = task.stack_rank
      task_changes[:group] = { id: task.group.id, name: task.group.name } unless task.group.nil?
      task_changes[:assigned_to] = {id: task.owner.id, name: task.owner.name} unless task.owner.nil?
      task_changes[:custom_fields] = task.task_custom_activity
      if task.ola_policy_id.present?
        task_changes[:ola_policy] = { id: task.ola_policy_id, name: task.ola_policy.name, ola_workspace_id: task.ola_policy.workspace_id }
        unless task.ola_policy_detail.override_bhrs
          business_calendar_config = Group.default_business_calendar(task.group)
          task_changes[:ola_policy].merge!( { bh_id: business_calendar_config.id, bh_name: business_calendar_config.name, bh_workspace_id: business_calendar_config.workspace_id } )
        end
      end
    rescue Workflow::Exceptions::Action::TaskCreationError => err
      task_changes = handle_task_errors(result, act_on, err)
    rescue ActiveRecord::Rollback => err
      Rails.logger.error("Task rollback error - #{err.inspect}")
      NewRelic::Agent.notice_error(Workflow::Exceptions::Action::CustomRollback.new("Task rollback | act_em: - #{err.message} | act_ec: - #{err.class}"))
    rescue => err
      NewRelic::Agent.notice_error(Workflow::Exceptions::Action::UnexpectedError.new("Unexpected error while adding task | act_em: - #{err.message} | act_ec: - #{err.class}"))
    ensure
      return external_attr[:rule].set_action_change(:add_task, task_changes) if external_attr[:rule]
    end
  end

  def make_approval(act_on,approver_id,user_id,approval = nil, auto_approve=false)
    from = find_from_email(act_hash[:email_from], act_on) if act_hash[:email_from]
    if Account.current.parallel_approvals?
      default_template = act_hash[:default_template]
      if default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE
        description = act_hash[:email_body] if act_hash[:email_body]
        subject = act_hash[:email_subject] if act_hash[:email_subject]
      end
    end
    if approval.nil?
      approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      if act_on.is_a?(Helpdesk::Ticket) && act_on.onboarding? && auto_approve
        approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
        remark =[[approval_status.to_i, I18n.t("js_translations.employee_onboarding.pre_approval"), Time.zone.now.to_i]]
      end
      level_id = triggerable_approval_level(act_on)
      approval_object = { user_id: user_id, member_id: approver_id, level_id: level_id,
      approval_status: approval_status, remark: defined?(remark) && remark, from: from }
      approval_object_for_not_default_template = approval_object.merge({ description: description, subject: subject, default_template: default_template })
      approval = (Account.current.parallel_approvals? && (default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE)) ? act_on.approvals.build(approval_object_for_not_default_template) : act_on.approvals.build(approval_object)
      add_system_changes(approval, act_on)
    elsif !approval.approval_requested?
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      approval.user_id = user_id
      approval.from = from
      if Account.current.parallel_approvals?
        approval.default_template = default_template
        if default_template == Workflow::Constants::NOT_DEFAULT_TEMPLATE
          approval.description = description
          approval.subject = subject
        end
      end
      add_system_changes(approval, act_on)
      approval.save!
    end
    self.external_attr[:rule].set_action_change(:send_approval_mail,{
      id: approval.member_id,
      name: approval.member.name
    }) if self.external_attr[:rule]
  end

  def single_user_lookup(evaluate_on)
    lookup_field = act_hash[:sr_lookup_fields]
    item_id, field = lookup_field.first
    req_item = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: item_id)
    return nil unless req_item.present?
    value_hash = req_item.lookup_ids_hash
    Account.current.all_users.find_by(id: value_hash[field["value"]]) if value_hash[field["value"]].present?
  end

  def send_email_to(act_on)
    begin
      act_on.instance_variable_set(:@active_context_selector, active_context_selector)
      email_data = Workflow::ModuleFactory.get_email_transformer(act_on.class.name.demodulize.downcase.to_sym).new(act_hash, act_on, doer, act_on).execution_format
      Rails.logger.info(email_data.inspect)
      if email_data[:email_to].present?
        send_to_emails = email_data[:email_to] | email_data[:email_bcc] | email_data[:email_cc]
        EmailHelper.batch_emails(send_to_emails) do |batch_receipients|
          send_internal_email(act_on, batch_receipients, email_data[:email_to], email_data[:email_config], email_data[:email_bcc], email_data[:email_cc])
        end
      end
      condition = email_data[:meta].any? { |_key, value| value.present? }
      external_attr[:rule].set_action_change(:send_email_to, email_data[:meta]) if external_attr[:rule] && condition
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Action::SendEmailException.new("Error in send email | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info("Exception occured in send email:: #{e.backtrace}, inspect:: #{e.inspect}")
    ensure
      act_on.remove_instance_variable(:@active_context_selector) if act_on.instance_variable_defined?(:@active_context_selector)
    end
  end

  def active_context_selector
    if Account.current.er_subflows? && external_attr[:rule].workflow.subflow?
      :@subflow_meta
    elsif Account.current.er_wf_loop_node? && external_attr[:rule].workflow.loop_block?
      :@loop_block_meta
    else
      :@workflow_meta
    end
  end

  def valid_requester?(user, act_on)
    pu = true
    if act_on.is_a?(Itil::Change)
      cf = Account.current.change_fields.find_by(field_type: 'default_requester')
      pu = cf.populate_users.present?
    end

    if user
      md = "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize
      user_in_scope = md.fetch('user_belongs_to_scope?', user, act_on.workspace)

      case
      when !user_in_scope
        [false, 'user_not_found']
      when !pu && !user.agent?
        [false, 'invalid_config']
      else
        [true, nil]
      end
    else
      [false, 'user_not_found']
    end
  end

  def set_requester(act_on)
    tl = ::Utils::TaggedLogger

    flag_enabled = Account.current.er_wf_set_req? || Account.current.er_wf_qw_msp?
    (flag_enabled && [Helpdesk::Ticket, Itil::Change].include?(act_on.class)) || return

    r = try_get_requester(act_on, act_hash)
    ok, error_text = valid_requester?(r, act_on)
    d =
      if ok
        act_on.requester = r
        add_activity(I18n.t('automations.actions_list.activity_default', key: 'Requester', value: r.name))
        {id: r.id, name: r.name, status: true}
      else
        add_activity('<b>Unable to set Requester.</b>')
        tl.info("user could not be found or invalid configuration | reason = #{error_text} | action = #{act_hash}", 'SetReq')
        {status: false, reason: error_text}
      end

    external_attr[:rule].try(:set_action_change, :set_requester, d)
    true
  rescue => e
    NewRelic::Agent.notice_error(Workflow::Exceptions::Action::UnexpectedError.new("Error while setting requestor | act_em: - #{e.message} | act_ec: - #{e.class}"))
    tl.info("exception message = #{e.message} | action = #{act_hash}", 'SetReq')
    tl.info("exception backtrace = #{e.backtrace}", 'SetReq')
    false
  end

  def set_request_for(act_on)
    tl = ::Utils::TaggedLogger

    ((Account.current.er_wf_set_req? || Account.current.er_wf_qw_msp?) && act_on.is_a?(Helpdesk::Ticket) && act_on.service_request?) || return

    r = try_get_requester(act_on, act_hash)
    ok, error_text = valid_requester?(r, act_on)
    d =
      if ok
        act_on.itil_ticket.requested_for = r.id
        add_activity(I18n.t('automations.actions_list.activity_default', key: 'Request For', value: r.name))
        {id: r.id, name: r.name, status: true}
      else
        tl.info("user could not be found or invalid configuration | reason = #{error_text} | action = #{act_hash}", 'SetReqFor')
        add_activity('<b>Unable to set Request For.</b>')
        {status: false, reason: error_text}
      end

    external_attr[:rule].try(:set_action_change, :set_request_for, d)
    true
  rescue => e
    NewRelic::Agent.notice_error(Workflow::Exceptions::Action::UnexpectedError.new("Error while setting requestor for | act_em: - #{e.message} | act_ec: - #{e.class}"))
    tl.info("exception message = #{e.message} | action = #{act_hash}", 'SetReqFor')
    tl.info("exception backtrace = #{e.backtrace}", 'SetReqFor')
    false
  end

  def try_get_requester(act_on, action)
    su = Account.current.system_user_from_cache
    ul = -> (id) do
      if id.to_s == su.try(:id).to_s
        su
      else
        id.presence && Account.current.users.find_by(id: id)
      end
    end
    vs = action[:value].to_s

    case
    when action[:readers].present?
      ul.call(vs)

    when action[:lookup_data].present?
      n = action[:lookup_data].first
      v = act_on.field_value(n, :id)
      ul.call(v)

    when action[:sr_lookup_fields].present?
      act_on.respond_to?(:requested_catalog_items) || return

      item_id = action[:sr_lookup_fields].keys.first
      ri = act_on.requested_catalog_items.includes(:item).order('id').find_by(item_id: item_id)
      v = ri && ri.lookup_ids_hash[vs]
      ul.call(v)

    when vs == DEPARTMENT_HEAD.to_s
      act_on.department_head

    when vs == REPORTING_MANAGER.to_s
      act_on.actual_requester.try(:reporting_manager)

    when vs.to_i > 0
      ul.call(vs)
    end
  end

  def send_approval_mail(act_on)
    Rails.logger.info("Send Approval Mail: act_on_id - #{act_on.id}, act_on_model_changes - #{act_on.changes.inspect}, act_on_saved_changes #{act_on.saved_changes.inspect}, action_hash - #{act_hash.inspect}")
    if Account.current.approvals_writes_to_service?
      return if act_on.is_a?(Helpdesk::Ticket) && !act_on.service_request?
      approval_workflow_create_object = Approval::Workflow::ApprovalGroupCreationHandler.new(
        act_on: act_on, va_action: self, act_hash: act_hash
      )
      return approval_workflow_create_object.send_approval_mail unless Account.current.parallel_approvals?

      return approval_workflow_create_object.record_workflow_approval_info
    end

    curr_account = Account.current || act_on.account
      if act_on.is_a?(Helpdesk::Ticket)
        values = value.is_a?(String) ? value.split(',') : value
        handle_lookup_data(act_on, values) if lookup_data?(act_on)
        return unless act_on.service_request?
        handle_lookup_fields(act_on, values) if service_request_lookup?(act_on)
      else
        # for change, In workflow, it is a hash with key as cab id
        values = approval_mail_list || []
        handle_lookup_data(act_on, values) if lookup_data?(act_on)
      end
      @current_level_approval = act_on.approval_level
      trig_level_id = triggerable_approval_level(act_on)
      user_id = curr_account.system_user_from_cache.id
      peer_responded_approvals = act_on.approvals.peer_responded_approvals
      values = Array(values).compact
      approvers = values.map(&:to_i) - peer_responded_approvals.where(level_id: trig_level_id).map(&:member_id) # mail should not be sent to approvals in peer_responded state
      onb_or_offb_request = act_on.onboarding? ? (act_on.onboarding_request || act_on.major_ticket.try(:onboarding_request)) : nil if act_on.is_a?(Helpdesk::Ticket)
      index_of_head = approvers.index(Va::Action::DEPARTMENT_HEAD)
      approvers = get_dept_head(act_on, index_of_head, approvers, onb_or_offb_request) if index_of_head
      index_of_reporting_manager = approvers.index(Va::Action::REPORTING_MANAGER)
      approvers = get_reporting_manager(act_on, index_of_reporting_manager, approvers, onb_or_offb_request) if index_of_reporting_manager
      # Send Approval mail action for Impacted Services in Change
      if act_on.is_a?(Itil::Change) && approvers.index(Va::Action::IMPACTED_SERVICES_OWNERS)
        approvers.delete(Va::Action::IMPACTED_SERVICES_OWNERS)
        get_impacted_services_owner(act_on, approvers)
      end
      if approvers.empty?
        Itil::Notifier.send_with_sidekiq(:workflow_failure, act_on, {id: act_on.human_display_id, email: act_on.actual_requester.email}) if act_on.owner
        self.external_attr[:rule].set_action_change(:workflow_approval_failed,{req_email: act_on.actual_requester.email}) if self.external_attr[:rule]
      else
        member_emails = []
        approvers = curr_account.users.where(id: approvers).select("id, name, email, #{User.last_name}")
        member_approval = Hash[act_on.approvals.map{|app|[app.member_id, app]}]
        action_changes = nil
        RequestStore[:do_not_reload_approvals_from_wf] = true
        workflow_id = external_attr[:rule].try(:workflow_id) if external_attr[:rule]
        Rails.logger.tagged('send_approval_mail_action') { Rails.logger.info("account_id=#{curr_account.id},act_on_id=#{act_on.id},act_on_type=#{act_on_type(act_on)},act_on_approval_status=#{act_on.try(:approval_status)},workflow_id=#{workflow_id},request_uid=#{Thread.current[:message_uuid]}") }
        approvers.each do |approver|
          auto_approval = @auto_approver_id && @auto_approver_id.include?(approver.id)
          begin
            approval_obj = member_approval[approver.id]
            approval_obj = nil if approval_obj.nil? || (approval_obj.level_id != trig_level_id)
            action_changes = make_approval(act_on,approver.id,user_id,approval_obj, auto_approval)
            member_emails << approver.email
          rescue => e
            NewRelic::Agent.notice_error(Workflow::Exceptions::Action::UnexpectedError.new("Error at send approval mail | act_em: - #{e.message} | act_ec: - #{e.class}"))
          end
        end
        # updating act_on's approval status in memory
        update_approval_status(act_on, trig_level_id)
        approval_type(act_on, act_hash[:approval_type]) if act_hash[:approval_type].present?
        act_on.add_approvers_to_cc(member_emails)
        Itil::Notifier.notify_change_agent_on_cab_submit(Itil::EmailNotification::SUBMIT_CHANGE_TO_CAB,
                                         act_on, approvers.map{|a| a.name}) if act_on.is_a?(Itil::Change) && act_on.owner && approvers[0]
        @current_level_approval = nil
        # make_approval will return external_attr[:rule] hash and we are returning it here. as like every other actions so that @actions_performed will work without issues
        action_changes
      end
  end

  # setting the approval type for the current approval chain associated with the entity
  def approval_chain_rule(act_on)
    if act_on.workflow_approval_info.blank?
      system_changes = fetch_system_changes(act_on, self)
      Approval::Workflow::ApprovalGroupCreationHandler.initialize_workflow_approval_info(act_on: act_on, va_action: self, system_changes: system_changes)
    end
    act_on.workflow_approval_info[:approval_chain_rule] = value.to_i
  end

  def get_application_user(act_on, index_of_app_user, approvers)
    approvers[index_of_app_user] = act_on.user.id
    return approvers
  end

  def get_assignee_of_tasks(act_on, target_users)
    target_users.push(*act_on.itil_tasks.where.not(owner_id: nil).pluck(:owner_id)) if target_users.delete(Va::Action::ASSIGNEE_OF_TASKS)
  end

  def get_cc_emails_for_share(act_on, target_users)
    target_users.push(*Account.current.users.where(email: act_on.cc_email[:cc_emails]).ids) if target_users.delete(Va::Action::ALL_CC_USERS)
    target_users.push(*Account.current.users.where(email: act_on.cc_email[:reply_cc].map { |email| email.split('<').last.split('>').first }).ids ) if target_users.delete(Va::Action::REPLY_CC_USERS)
  end

  def get_department_head(act_on, target_users)
    index_of_head = target_users.index(Va::Action::DEPARTMENT_HEAD)
    target_users = get_dept_head(act_on, index_of_head, target_users) if index_of_head
    target_users
  end

  def get_requested_for(act_on, target_users)
    target_users.push(act_on.requested_for) if target_users.delete(Va::Action::REQUESTED_FOR)
    return unless target_users.delete(Va::Action::REQUESTER)
    requester = act_on.actual_requester
    return if requester.nil?
    target_users.push(requester.id)
  end

  def get_owner(act_on, target_users)
    target_users.push(act_on.responder ? act_on.responder.id : nil) if target_users.delete(Va::Action::OWNER)
  end

  def get_event_performing_agent(act_on, target_users)
    target_users.push(doer.agent? ? doer.id : nil) if target_users.delete(Va::Action::EVENT_PERFORMER)
  end

  def get_approvers_of_ticket(act_on, target_users)
    return unless target_users.delete(Va::Action::APPROVERS)
    Account.current.approvals_writes_to_service? ? get_approvals_from_service(act_on, target_users) : target_users.push(*act_on.approvals.map(&:member_id) )
  end

  def get_approvals_from_service(act_on, target_users)
    req_body = {
      scopes: [
        {
          name: 'approvals_by_approvable',
          arguments: {
            approvable_id: act_on.id,
            approvable_type: act_on.class.to_s
          }
        }
      ]
    }
    result = ::Approval::ApprovalActionService.call(params: req_body, action: :filter_multiple_approvals)
    return unless result.success?
    target_users.push(*result.response[:approvals].map { |approval| approval[:member_id] })
  end

  def send_to_pagerduty(act_on)
    SidekiqWorker.enqueue(Integrations::PagerdutyWorker, {:event => "trigger_event" , :act_on_id => act_on.id , :act_on_class => act_on.class.name}) if Account.current.installed_app_data(:pagerduty)
  end

  def add_fr_task(act_on)
    current_account = Account.current || act_on.account
    return unless valid_fr_call?(act_on, current_account)
    resolved_params = fr_call_resolved_props(act_on, act_hash)
    uuid_to_user_emails = convert_uuid_to_emails(act_hash, act_on)
    params = {
        issue: {
            title: resolved_params[:title], description: resolved_params[:description],
            issue_type_id: act_hash[:issue_type_id], reporter_email: uuid_to_user_emails.dig('reporter_details', :email),
            start_date: resolved_params[:start_time].to_s, due_by: resolved_params[:end_date].to_s,
            owner_email: uuid_to_user_emails.dig('owner_details', :email), priority_id: act_hash[:priority_id]
        },
        placeholder: {
            projectId: act_hash[:project_id], resourceId: act_on.display_id, resourceType: resolved_params[:type]
        },
        remote_resource_id: act_on.display_id, remote_resource_type: resolved_params[:type],
        meta: { subject: act_on.subject }
    }
    trigger_fr_call(:create_issue, params, "issue", act_on_type(act_on))
  end

  def add_fr_project(act_on)
    current_account = Account.current || act_on.account
    return unless valid_fr_call?(act_on, current_account)
    resolved_params = fr_call_resolved_props(act_on, act_hash)
    uuid_to_user_emails = convert_uuid_to_emails(act_hash, act_on)
    params = {
        project: {
            name: resolved_params[:title], owner_email: uuid_to_user_emails.dig('owner_details', :email),
            description: resolved_params[:description], public_workspace: act_hash[:project_privacy], project_category: act_hash[:project_type],
            start_date: resolved_params[:start_time].to_s, end_date: resolved_params[:end_date].to_s,
            user_emails: uuid_to_user_emails['user_details'], template_project_id: act_hash[:template_project_id]
        },
        remote_resource_id: act_on.display_id, remote_resource_type: resolved_params[:type],
        meta: { subject: act_on.subject }
    }
    trigger_fr_call(:create_fr_project, params, "project", act_on_type(act_on))
  end

  def disable_asset_discovery(act_on)
    act_on.is_discovery_enabled = false
    true
  end

  def update_ticket_due_by(act_on)
    Rails.logger.info "Skipping update_ticket_due_by value: #{act_hash[:value]}" and return if act_hash[:value].present? && (act_hash[:value] < act_on.created_at_date)

    act_on.manual_dueby = true
    act_on.due_by = act_hash[:value]
  end

  private

    # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def convert_uuid_to_emails(act_hash, act_on)
      project_members_info = {}
      current_account = Account.current || act_on.account
      members_uuids = act_hash[:user_uuids] || []
      has_reporter_id = act_hash[:reporter_uuid].present? && USER_TYPES.exclude?(act_hash[:reporter_uuid])
      members_uuids << act_hash[:owner_uuid] if USER_TYPES.exclude? act_hash[:owner_uuid]
      members_uuids << act_hash[:reporter_uuid] if has_reporter_id
      members_data = current_account.authorizations.includes(:user).where(uid: members_uuids).each_with_object({}) { |a, o| o[a.uid] = {email: a.user.email} }
      project_members_info['reporter_details'] = {email: act_on.safe_send(act_hash[:reporter_uuid])&.email} if USER_TYPES.include? act_hash[:reporter_uuid]
      if USER_TYPES.include? act_hash[:owner_uuid]
        project_members_info['owner_details'] = {email: act_on.safe_send(act_hash[:owner_uuid])&.email}
      else
        project_members_info['owner_details'] = members_data[act_hash[:owner_uuid]] || {}
        if has_reporter_id
          project_members_info['reporter_details'] = members_data[act_hash[:reporter_uuid]]
          members_data.delete(act_hash[:reporter_uuid])
        end
        members_data.delete(act_hash[:owner_uuid])
      end
      project_members_info['user_details'] = members_data.values
      project_members_info
    end
    # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

    def valid_fr_call?(act_on, current_account)
      return false if !(act_on.is_a?(Helpdesk::Ticket) || act_on.is_a?(Itil::Change))
      @installed_app = current_account.fr_app
      # workflow should be executed only for new gen project mgmt (FS-FR V3)
      return @installed_app.present? && current_account.features_included?(:fr_project)
    end

    def fr_call_resolved_props(act_on, act_hash)
      if act_on.is_a?(Helpdesk::Ticket)
        entity_type = "ticket"
        type = 'Helpdesk::Ticket'
      else
        entity_type = "change"
        type = "Change"
      end

      start_time = Time.zone.parse(Liquid::Template.parse(act_hash[:start_date]).render({entity_type => act_on, "current_date_time" => Time.zone.now}))&.utc
      due_by = start_time + act_hash[:end_date].to_i.days if start_time

      # in Itil::ItilModuleDrop and ::Ticket::TicketDrop description_text is used to get the 'description' field of Tickets and Changes
      act_hash[:title].gsub!("{{#{entity_type}.description}}", "{{#{entity_type}.description_text}}")
      act_hash[:body_html_desc].gsub!("{{#{entity_type}.description}}", "{{#{entity_type}.description_text}}")

      {
          type: type, start_time: start_time, end_date: due_by,
          title: Liquid::Template.parse(act_hash[:title]).render({entity_type => act_on})[0..245],
          description: Liquid::Template.parse(act_hash[:body_html_desc]).render({entity_type => act_on})
      }
    end

    def user_email(property, act_on)
      property.in?(USER_TYPES) ? act_on.safe_send(property)&.email : property
    end

    def additional_items_requested?(act_on, onb_request)
      requested_item_ids = act_on.requested_catalog_items.pluck(:item_id)
      # JSON is being initialized to 2 in va/webhooks/constants. Hence, the below usage
      form_item_ids = onb_request.filled_actor_data(FormService::EmpOnboardingConstants::ACTORS_BY_TOKEN[:reporting_manager]).item_data.keys.map(&:to_i)

      (requested_item_ids - form_item_ids).present?
    end

    def get_group(act_on) # this (g == 0) is kind of hack, same goes for agents also.
      g_id = act_hash[:email_to].to_i
      (g_id == ASSIGNED_GROUP) ? act_on.group : WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: act_on.workspace).call.find_by(id: g_id)
    end

    def get_agent(act_on)
      a_id = act_hash[:email_to].to_i
      case a_id
      when ASSIGNED_AGENT
        act_on.responder
      when EVENT_PERFORMER
        doer.agent? ? doer : nil
      else
        act_on.account.users.find_by(id: a_id)
      end
    end

    def get_watchers(value)
      if value.kind_of?(Array)
        value
      elsif value.present?
        Array(value.to_s)
      else
        []
      end.map(&:to_i)
    end

    def send_internal_email(act_on, receipients, to_emails = nil, from = nil, bcc_emails = nil, cc_emails = nil)
      # act_on.account.make_current #Is this required?
      receips = to_emails.nil? ? receipients : to_emails
      if act_on.is_a?(Helpdesk::Ticket)
        Helpdesk::TicketNotifier.internal_email(act_on, receipients,
                                                substitute_placeholders(act_on, :email_body, act_hash), receips,
                                                substitute_placeholders(act_on, :email_subject, act_hash), EmailHelper::SYSTEM,
                                                from, bcc_emails, cc_emails, include_attachment(act_hash, act_on)).deliver_custom
      else
        Itil::Notifier.email_notification({
            mod: act_on,
            orig_content: act_hash[:email_body].to_s,
            email_body: substitute_placeholders(act_on, :email_body, act_hash).html_safe,
            recipients: receips,
            smtp_envelope_to: receipients,
            subject: substitute_placeholders(act_on, :email_subject, act_hash),
            email_type: EmailHelper::SYSTEM,
            bcc_emails: bcc_emails,
            cc_emails: cc_emails
        }).deliver_custom
      end
    end

  def assign_custom_field(act_on, field, value)
    if act_on.is_a?(Helpdesk::Ticket) && act_on.respond_to?(field)
        act_on.safe_send "#{field}=", value
    elsif act_on.is_a?(Cmdb::ConfigItem) && @act_hash[:setter].present?
      act_on.safe_send("#{@act_hash[:setter]}=", {name: field, value: value})
    else
      act_on.safe_send("#{field}=", value) if act_on.respond_to?(field)
    end
  end

  def invalid_agent_group_combination act_on, user_id, group_id
    user_id.present? && group_id.present? && !(WorkspaceStrategies::Scoper::Base.new(mod: :agent_groups, workspace: act_on.workspace).call.where(user_id: user_id, group_id: group_id, observer: false).exists?)
  end

  def include_attachment(act_hash, act_on)
    {}.tap do |params|
      params[:attachment] = act_on.attachment_list({ attachments: true, item_attachments: true }) if act_hash[:email_body].to_s =~ /{{include_attachments}}/
    end
  end

  def single_user_ticket_lookup(evaluate_on)
    field_name = lookup_data_value.first
    val = evaluate_on.field_value(field_name, :id)
    return if val.blank?
    Account.current.all_users.find_by(id: val, deleted: false)
  end

  def evaluate_setter_block_with_itil?(evaluate_on)
    # excluding archived ticket fields in automator execution.
    # Since setter key is used for other config types too, we are blacklisting (archived fields) here
    (evaluate_on.is_a?(Helpdesk::Ticket) && (Workspace.current_workspace(evaluate_on.workspace_id).memoized_archived_ticket_fields.key?(act_hash[:name].to_s) || Workspace.current_workspace(evaluate_on.workspace_id).memoized_archived_ticket_fields_by_column_name.key?(act_hash[:name].to_s))) ? false : true
  end

  def handle_custom_exception_with_itil(err)
    Rails.logger.info("Action error from ruleEngine - #{err.message}")
    Rails.logger.info("Action error from ruleEngine - #{err.backtrace}")
    if err.message.include?("wrong constant name")
      Rails.logger.info("The field #{act_hash && act_hash[:name]} might be deleted/corrupted")
      NewRelic::Agent.notice_error(Workflow::Exceptions::Action::InvalidConfiguration.new("The field might be deleted/corrupted"))
    else
      NewRelic::Agent.notice_error(Workflow::Exceptions::Action::UnexpectedError.new("For Va::Action #{act_hash && act_hash[:name]} - #{(act_hash && act_hash[:setter]).inspect} Exception | act_em = #{err.message} | act_ec = #{err.class}"), {})
    end
  end

  def parent_entity_filter_params(task_parent)
    { parent_owner_id: task_parent.owner_id, parent_group_id: task_parent.group_id, parent_status_id: task_parent.status, parent_workspace_id: task_parent.workspace_id}
  end

  def construct_add_task_params(act_on)
    owner_id = task_group_agent('agent') ? act_on.owner_id : act_on.account.technicians.find_by(id: @act_hash[:assign_to]).try(:id)
    group_id = task_group_agent('group') ? act_on.group_id : act_on.account.groups.find_by(id: @act_hash[:group_belongs]).try(:id)
    user_id = act_on.requester.try(:id)
    notify_before = @act_hash[:notify_before].to_i
    due_date = (Time.zone.now + @act_hash[:due_in].to_i).utc.iso8601
    title_val = (!@act_hash[:title]) ? @act_hash[:identity].to_sym : (:title)
    @task_title = Helpdesk::HtmlSanitizer.plain(substitute_placeholders(act_on, title_val, @act_hash).truncate(Itil::ItTask::MAX_TITLE_LEN)).strip
    description = substitute_placeholders(act_on, :note, @act_hash)
    taskable_ticket_status = act_on.status  if act_on.status_changed? && act_on.instance_of?(Helpdesk::Ticket)
    task_params = {title: @task_title, description: description, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], owner_id: owner_id, user_id: user_id, group_id: group_id, notify_before: notify_before, due_date: due_date, taskable_ticket_status: taskable_ticket_status}
    add_workspace_id_to_task_params(act_on, task_params)
    task_params[:custom_fields] = @act_hash[:custom_field] if @act_hash[:custom_field]
    format_custom_fields_in_task_params(act_on, task_params) if task_params[:custom_fields].present?
    task_params
  end

  def task_group_agent(attribute)
    return false unless Account.current.multi_workspace_mode? && @act_hash[:workspace_id].present? && @act_hash[:workspace_id].to_s == DYNAMIC_TASK_VALUE
    case attribute
    when 'agent'
      @act_hash[:assign_to].to_s.eql?(DYNAMIC_TASK_VALUE)
    when 'group'
      @act_hash[:group_belongs] && @act_hash[:group_belongs].to_s.eql?(DYNAMIC_TASK_VALUE)
    end
  end

  def add_workspace_id_to_task_params(act_on, task_params)
    if Account.current.multi_workspace_mode? && @act_hash[:workspace_id].to_i.zero?
      task_params[:workspace_id] = act_on.workspace_id
    else
      workspace = act_on.account.workspaces_from_cache_by_display_ids[@act_hash[:workspace_id].to_i]
      task_params[:workspace_id] = workspace.try(:display_id) || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end
  end

  def format_custom_fields_in_task_params(act_on, task_params)
    active_fields = Account.current.send("#{act_on.class.name.demodulize.downcase}_task_form").active_custom_fields.index_by(&:name)
    task_params[:custom_fields].each do |field_name, val|
      unless active_fields.include?(field_name.to_s)
        task_params[:custom_fields].delete(field_name)
        next
      end
      field_obj = active_fields[field_name.to_s]
      if val.to_s.present?
        transform_field_value(field_obj, task_params, val)
      else
        task_params[:custom_fields][field_name] = nil
      end
    end
  end

  def transform_field_value(field_obj, task_params, val)
    if field_obj.field_type.eql?(:custom_dropdown)
      valid_choices = field_obj.choices.map { |choice| choice.id.to_i }
      task_params[:custom_fields][field_obj.name.to_sym] = valid_choices.include?(val.to_i) ? val.to_i : nil
    elsif field_obj.field_type.eql?(:custom_number)
      task_params[:custom_fields][field_obj.name.to_sym] = val.to_i
    end
  end

  def handle_task_errors(result, act_on, _err)
    add_activity("Failed to add task as <b>#{result.item.errors.full_messages}</b>")
    Rails.logger.error("Error occured in add_task for account - #{act_on.account_id} - error - #{result.item&.errors&.full_messages}")
    NewRelic::Agent.notice_error(Workflow::Exceptions::Common::CustomRollback.new('Task rollback'))
    {
      success:  false,
      title: @task_title,
      failure_message: task_failure_message(result)
    }
  end

  def task_failure_message(result)
    task_obj = result.item
    # setting the error message as a plain string instead of hash, so that it is seen properly in activities.
    task_obj.errors.messages.each do |key, val|
      next unless val.first.is_a?(Hash) && val.first.key?(:message)
      task_obj.errors.messages[key] = [val[0][:message]]
    end
    task_obj.errors.full_messages.join(', ')
  end
end

RuleEngine::Action.send :include, Va::Action
