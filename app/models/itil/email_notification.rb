class Itil::EmailNotification < EmailNotification

	self.table_name = "email_notifications"

	include Itil::EmailNotificationConstants
  after_update :sla_tickets_update_on_toggling, :if => :toggled_on?
  has_one :notification_settings , :class_name => "Itil::NotificationSetting", :dependent => :destroy
  accepts_nested_attributes_for :notification_settings, :update_only => true
  before_update :sanitize_emojis, if: -> { EMP_ONBOARDING_OFFBOARDING_NOTIFICATION.include? notification_type }
  after_commit :populate_agent_configuration, on: :create
  after_commit :remove_agent_configuration, on: :destroy
  after_commit :update_template_in_ocs, on: :update, if: -> { notification_type == OCS_EP_NOTIFICATION }

  USERS_NOTIFICATIONS = [USER_ACTIVATION, USER_INVITATION_FRESHID, AGENT_API_KEY_ENABLED, AGENT_API_KEY_DISABLED, PORTAL_ACCESS_MODIFIED, PORTAL_ACCESS_REMOVED].freeze
  EMAIL_NOTIFICATION_RANGE = { :default => (1..100), :ticket => (1..200), :problem => (201..300), :change => (301..400), 
                                :release => (401..500), :task => (501..600), :cmdb => (601..700), :contract => (701..800),
                                project: (801..900), purchase_order: (1000..1100), fr_project: (1101..1200), oncall_scheduling: (1201..1300),
                                workspace: (1300..1400), status_page: (1401..1500), journey: (1701..1800) }

  # Only these notifications are overridable at client level in MSP mode
  def self.msp_overridable_notifications
    ([
      NEW_TICKET, COMMENTED_BY_AGENT, TICKET_CLOSED, TICKET_RESOLVED, NEW_TICKET_CC, PUBLIC_NOTE_CC, TICKET_SHARED_CC, TICKET_RESOLVED_CC, TICKET_CLOSED_CC
    ].tap { |n| n.concat([SERVICE_REQUEST_APPROVAL, SERVICE_REQUEST_APPROVED_OR_REJECTED, REQUESTED_ITEM_STAGE_CHANGE]) if Account.current&.features_included?(:service_catalog) } + USERS_NOTIFICATIONS).freeze
  end

  EMAIL_NOTIFICATION_RANGE.each_key do |s|
    scope "#{s}_notifications".to_sym, -> { where(notification_type: EMAIL_NOTIFICATION_RANGE[s]) }
  end

  # The following two scopes are used only for MSP accounts
  scope :overridable_ws_notifications, -> { where(notification_type: msp_overridable_notifications) }

  scope :exclude_overridable_global_notifications, -> { where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, notification_type: msp_overridable_notifications) }

  scope :user_notifications, -> { where(notification_type: USERS_NOTIFICATIONS) }

  AGENT_NOTIFICATION = [
                          NEW_TICKET, PROBLEM_CREATED, NEW_INCIDENT_ASSOCIATED_TO_PROBLEM, INCIDENT_DETACHED_FROM_PROBLEM,
                          PROBLEM_CLOSED, CHANGE_CREATED, NEW_PROBLEM_ASSOCIATED_TO_CHANGE, PROBLEM_DETACHED_FROM_CHANGE,
                          CHANGE_CLOSED, RELEASE_CREATED, NEW_CHANGE_ASSOCIATED_TO_RELEASE, CHANGE_DETACHED_FROM_RELEASE,
                          RELEASE_CLOSED
                        ]

  def self.requester_stage_notification(account = Account.current, enable_requester_notification = true, workspace_id = nil)
    params = {
      notification_type: REQUESTED_ITEM_STAGE_CHANGE,
      account_id: account.id,
      requester_notification: enable_requester_notification,
      agent_notification: false,
      requester_template: '<p>Dear {{ticket.requester.name}},<br><br>The  following item(s) have been {{stage}}. <br><br>{{cancel_reason}} <br><br>
          {{items_list}}<br><br>  To view the status of your ticket or add comments, please visit {{ticket.url}} <br><br>Sincerely,<br>  
          {{service_desk_name}} Support Team</p>',
      requester_subject_template: "Item {{stage}} - {{ticket.subject}}",
      version: 2
    }
    params[:workspace_id] = workspace_id if workspace_id
    params
  end

  def has_agent?
    self.agents.present?
  end

  def contract_notification?
    EMAIL_NOTIFICATION_RANGE[:contract].include?(self.notification_type)
  end

  def purchase_order_notification?
    EMAIL_NOTIFICATION_RANGE[:purchase_order].include?(notification_type)
  end

  def asset_notification?
    EMAIL_NOTIFICATION_RANGE[:cmdb].include?(self.notification_type)
  end

  def workspace_notification?
    EMAIL_NOTIFICATION_RANGE[:workspace].include?(notification_type)
  end

  def ticket_notification?
    EMAIL_NOTIFICATION_RANGE[:ticket].include?(notification_type)
  end

  def itil_notification?
    [:problem, :change, :release].include?(instance_module_name)
  end

  def on_call_notification?
    EMAIL_NOTIFICATION_RANGE[:oncall_scheduling].include?(notification_type)
  end

  def status_page_notification?
    EMAIL_NOTIFICATION_RANGE[:status_page].include?(notification_type)
  end

  def project_task?
    self.notification_type > 810 && self.notification_type < 820
  end

  def fr_project_task_notification?
    FR_PROJECT_TASK_NOTIFICATIONS_LIST.include?(notification_type)
  end

  def fr_project_notification?
    EMAIL_NOTIFICATION_RANGE[:fr_project].include?(notification_type)
  end

  def journey_notification?
    EMAIL_NOTIFICATION_RANGE[:journey].include?(notification_type)
  end

  def set_notification_agent(agents)
    agents[self.id.to_s].each do |user_id|
        self.email_notification_agents.build(:account => account, :user => account.technicians.find(user_id))
    end
    self.save
  end

  def update_outdated(user)
    DynamicNotificationTemplate.where(:email_notification_id => self.id, 
    :category =>DynamicNotificationTemplate::CATEGORIES[user]).update_all({:outdated => true})
  end

  def api_name
    "#{token}#{API_NAME_MODULE_SEPARATOR}#{VISIBILITY_BY_VALUE[notification_visibility_value].downcase}#{API_NAME_MODULE_SEPARATOR}#{instance_config_language}"
  end

  def configuration_label
    token
  end

  def visible_configuration?
    VISIBILITY_BY_KEY[notification_type].present? && dynamic_notification_templates? && workspace&.api_name.present?
  end

  def configuration_id
    id || workspace.email_notifications.find_by(notification_type: notification_type)&.id
  end

  def blueprinter
    EmailNotificationBlueprint
  end

  def im_visibility
    return false if ignore_notifications.include?(notification_type)
    return !notification_type.eql?(EmailNotification::WORKSPACE_DELETED) if workspace_notification?
    return true unless [ VISIBILITY[:AGENT_AND_REQUESTER], VISIBILITY[:AGENT_ONLY], VISIBILITY[:REQUESTER_ONLY] ].include?(VISIBILITY_BY_KEY[notification_type])
    return visible_to_agent? if VISIBILITY[:AGENT_ONLY].eql?(VISIBILITY_BY_KEY[notification_type]) || im_agent_notification?
    visible_to_requester?
  end

  private

  def sanitize_emojis
    sanitizable_fields = %w(requester_template requester_subject_template) & changes.keys
    sanitizable_fields.each do |attr|
      send(attr).gsub!(emoji_regex, '')
    end
  end

  def emoji_regex
    /\p{Emoji_Presentation}/
  end

  def toggled_on?
    saved_changes[:agent_notification] && saved_changes[:agent_notification][1]
  end

  def sla_tickets_update_on_toggling
    begin
      case self.token #to avoid sending bulk delayed notifications on toggling ON 
      when :resolution_time_sla
        ActiveRecord::Base.execute("update helpdesk_tickets ht inner join helpdesk_schema_less_tickets st 
          on ht.id = st.ticket_id and ht.account_id = st.account_id 
          set isescalated = true, st.%s = %s 
          where ht.account_id = %s and due_by <= '%s' and status in (%s) 
          and ht.updated_at > '%s' and spam=false AND deleted=false AND status > 0",
          Helpdesk::SchemaLessTicket.escalation_level_column,
          Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX, account.id, Time.zone.now.to_fs(:db), 
          Helpdesk::TicketStatus.donot_stop_sla_statuses(account).join(','), 2.month.ago.to_fs(:db))
      when :first_response_sla  
        ActiveRecord::Base.execute("update helpdesk_tickets ht inner join helpdesk_ticket_states ts 
          on ht.id = ts.ticket_id and ht.account_id = ts.account_id 
          set fr_escalated = true where ht.account_id = ? and frDueBy <= ? and status in (?)
          and ts.first_response_time is NULL and ht.updated_at > ? and spam= false AND deleted=false AND status > 0", 
          account.id, Time.zone.now.to_fs(:db), Helpdesk::TicketStatus.donot_stop_sla_statuses(account), 2.month.ago.to_fs(:db)) 
      when :tkt_unattended_in_grp
        ActiveRecord::Base.execute("update helpdesk_tickets ht inner join helpdesk_ticket_states ts 
          on ht.id = ts.ticket_id and ht.account_id = ts.account_id 
          inner join `groups` grp on grp.id = ht.group_id and grp.account_id = ht.account_id set ts.group_escalated = true
          where ht.account_id = ? and DATE_ADD(ht.created_at, INTERVAL grp.assign_time SECOND) <= ? and status = ? 
          and ts.first_assigned_at is NULL and ht.updated_at > ? and spam= false AND deleted=false AND status > 0", 
          account.id, Time.zone.now.to_fs(:db), ::Ticket::TicketField::TicketStatus::OPEN, 2.month.ago.to_fs(:db)) 
      when :change_completion_sla_violation
        ::Change::Public::SlaService.new(current_tenant: workspace).update_changes_on_email_toggle
      when :problem_completion_sla_violation
        ::Problem::Public::SlaService.new(current_tenant: workspace).update_problems_on_email_toggle
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end

  def notification_visibility_value
    return VISIBILITY_BY_KEY[notification_type] unless agent_requester_visibility?
    im_agent_notification? ? VISIBILITY[:AGENT_ONLY] : VISIBILITY[:REQUESTER_ONLY]
  end

  def populate_agent_configuration
    return unless agent_requester_visibility?
    set_agent_notification
    populate_configuration
  end

  def remove_agent_configuration
    return unless agent_requester_visibility?
    set_agent_notification
    remove_configuration
  end

  def agent_requester_visibility?
    VISIBILITY_BY_KEY[notification_type].eql?(VISIBILITY[:AGENT_AND_REQUESTER])
  end

  def instance_module_name
    return :ticket if ticket_notification?
    EMAIL_NOTIFICATION_RANGE.find { |_key, range| range.include?(notification_type) }&.first
  end

  def instance_config_language
    dynamic_language ? dynamic_language : 'default'
  end

  def dynamic_notification_templates?
    return true unless dynamic_language
    dynamic_notification_templates.for_language(dynamic_language).present?
  end

  def config_module_type
    "#{instance_module_name.to_s.camelize}EmailNotificationConfiguration".to_sym
  end

  def can_populate_configuration?
    super && visible_configuration?
  end

  # Ignored notifications configurations to users based on specific features checks
  def ignore_notifications
    @ignore_notifications ||= begin
      ignore = [Itil::EmailNotificationConstants::TASK_RESOLUTION_TIME_OLA_VIOLATION]
      ignore << Itil::EmailNotificationConstants::CHANGE_COMPLETION_SLA_VIOLATION unless Account.current.change_sla_policy_enabled?
      ignore << Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION unless Account.current.problem_sla_policy_enabled?
      ignore
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
  def self.email_notifications_order(target_workspace = nil)
    check_feature = -> (feature) {
      [Workspace.current, target_workspace].compact.all? { |w| w.features_included?(feature) }
    }
    ic_order = InstanceManagement::Constants::TICKET_EMAIL_NOTIFICATIONS
    ic_order += InstanceManagement::Constants::PCR_EMAIL_NOTIFICATION if Workspace.current.itil_enabled? && (target_workspace.blank? || target_workspace.itil_enabled?)
    ic_order += InstanceManagement::Constants::ASSET_EMAIL_NOTIFICATION if check_feature.call(:cmdb)
    ic_order += InstanceManagement::Constants::CONTRACT_EMAIL_NOTIFICATION if check_feature.call(:contract)
    ic_order += InstanceManagement::Constants::TASK_EMAIL_NOTIFICATIONS
    ic_order += InstanceManagement::Constants::PURCHASE_ORDER_EMAIL_NOTIFICATION if check_feature.call(:purchase_order)
    ic_order += InstanceManagement::Constants::FR_PROJECT_EMAIL_NOTIFICATION if check_feature.call(:fr_project)
    ic_order += InstanceManagement::Constants::PROJECT_EMAIL_NOTIFICATION if check_feature.call(:project)
    ic_order += InstanceManagement::Constants::ON_CALL_SCHEDULING_EMAIL_NOTIFICATION if check_feature.call(:oncall_scheduling)
    ic_order += InstanceManagement::Constants::STATUS_PAGE_EMAIL_NOTIFICATION if check_feature.call(:status_page)
    ic_order += InstanceManagement::Constants::WORKSPACE_EMAIL_NOTIFICATIONS if Workspace.multi_workspace_mode?
    ic_order
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

  def update_dependency_im_configuration
    return unless can_populate_configuration? && notify_agents
    compute_dependencies(configuration)
  end

  def im_agent_notification?
    a_notification || notify_agents
  end

  def update_template_in_ocs
    Ocs::Worker::UpdateEmailTemplate.enqueue(workspace_id, notification_type)
  end
end
