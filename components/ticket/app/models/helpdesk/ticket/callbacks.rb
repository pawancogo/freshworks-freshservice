class Helpdesk::Ticket
    module Callbacks
    extend ActiveSupport::Concern

  included do
  include RedisDisplayId::Enabler
  include ::TimeTracking::AutoStartUtil

  before_validation :assign_flexifield, :if => :new_record?

  before_validation :populate_requester, :set_default_values, :subject_length

  before_validation :set_email_config_group_id, if: :new_record?

  before_validation :set_default_ticket_body, on: :create, unless: :ticket_body

  before_create :assign_email_config_and_product, :save_ticket_states, :add_created_by_meta, :set_sla_policy, :set_bh_policy, :build_reports_hash

  before_create :update_dueby, unless: :manual_sla?

  enable_redis_display_id key_proc: -> {
    "#{$redis_namespace}:#{::Redis::RedisKeys.key(:ticket_display_id, ::Account.current.id)}"
  }

  before_create :update_content_ids

  before_create_for_account :mark_as_spam, unless: :workspace_active?, mode: :msp

  before_update :assign_email_config, if: Proc.new { ::Account.current.msp_enabled? }

  before_update :set_sla_policy

  before_update :set_bh_policy

  # Skipping the callback for migrating the resolved/completed ticket
  before_update :update_dueby, if: -> { !manual_sla? && !(via_ws_migration_tool? && [::Ticket::TicketField::TicketStatus::RESOLVED, ::Ticket::TicketField::TicketStatus::CLOSED].include?(status)) }

  before_update :update_message_id, :if => :deleted_changed?

  before_update :unacknowledge, if: %i[ acknowledged_by_id group_id_changed? active? ], unless: :via_ws_migration_tool?

  before_save :set_acknowledged_time, if: %i[ acknowledged_by_id_changed? acknowledged_by_id ]

  before_save :unset_lsr_changes, if: :lsr_type_change? , unless: :via_ws_migration_tool?

  before_save :set_lsr_details ,:if => Proc.new {self.new_record? && self.loaner_service_request?}

  before_save :assign_tickets_to_agents, if: :agent_or_group_changed?, unless: :via_ws_migration_tool?

  before_save :unset_business_agent, if: :check_ba_restrict?, unless: :via_ws_migration_tool?

  before_save :update_ticket_related_changes, :load_ticket_status

  before_save_for_account :remove_invalid_responder_id, if: -> { check_agent_or_group_changed_or_ticket_reopen && !via_ws_migration_tool? }, mode: :itsm
  before_save_for_account :remove_invalid_responder_id_for_msp, if: -> { ::Account.current.msp_client_acl? && check_agent_or_group_changed_or_ticket_reopen && responder_id.present? }, mode: :msp

  before_save_for_account :remove_invalid_group_id, if: :ws_or_agent_or_group_changed?, mode: :itsm

  before_update :stop_recording_timestamps, :unless => :model_changes?

  before_update :check_deactivated_agent?
 
  after_update :start_recording_timestamps, :unless => :model_changes?

  before_save :update_resolution_time_by_bhrs, if: :resolution_updation_condition?

  before_save :assign_sender_email

  before_update :reset_mi_custom_fields, if: :mi_to_inc?

  before_update :update_summary_details, if: :ticket_summary_changed?

  before_update :remove_first_time_visit_key, if: -> { responder_id_changed? && Account.current.advanced_time_tracking? && first_time_visit_key_exists? }

  after_update :update_schema_less_ticket

  after_create :refresh_display_id, :create_meta_note

  after_commit :check_lsr_reminder, on: :update, :if => :lsr_reminder_conditions?
  after_commit :delete_lsr_req, on: :update
  
  after_commit :create_initial_activity, on: :create
  after_commit :pass_thro_biz_rules, on: :create, unless: :import_id
  # MI:ESM We used user_present_and_not_mi? instead of user_present? temporarily.
  # It would be inappropriate to publish and call VA WF related events without handling major incident.
  # We will be removing this after handling MI in WF in subsequent story.
  # Without this check, we will get uninitialized constant Va::Observer::Constants::MAJOR_INCIDENT_UPDATED
  # at lib/va/observer/ticket_observer_util.rb:45
  # Consider this as temporary check.
  after_commit :filter_observer_events, on: :update, if: :user_present_and_not_mi?
  after_commit :update_ticket_states, on: :update, unless: :via_ws_migration_tool?
  after_commit :update_show_predicted, on: :update
  after_commit -> { update_schema_less_ticket(false) }, on: :update
  after_commit :notify_on_update, :update_activity, on: :update, unless: :via_ws_migration_tool?
  after_commit :stop_timesheet_timers, :fire_update_event, on: :update
  after_commit :regenerate_reports_data, on: :update, :if => :regenerate_data? 
#  after_commit :update_group_escalation, on: :create, :if => :model_changes?  # moved this action behaviour to update_ticket_states method
  after_commit :publish_to_update_channel, on: :update, :if => :model_changes?
  after_commit :subscribe_event_create, on: :create, :if => :allow_api_webhook?
  after_commit :subscribe_event_update, on: :update, :if => :allow_api_webhook?
  after_commit :increment_daily_ticket_count, on: :create , :unless => :import_id
  after_commit :ticket_delete_restore , on: :update, :if => :service_request?
  after_commit :ticket_delete_restore_central, on: :update, if: :service_request?
  after_commit :ticket_agent_reassign, on: :update #For team huddle
  after_commit :update_alerts, on: [:create, :update, :destroy]
  after_commit :send_freddy_feedback, on: :create
  after_commit :update_service_health, if: :needs_health_update?
  after_update :save_text_and_para_fields, :save_multi_select_fields
  after_commit :update_associated_tasks, on: :update
  after_commit :update_resolution_summary, on: :update, if: :generate_resolution_summary?
  after_update :detach_changes, :detach_change_causes , :detach_journey_requests , if: :deleted
  after_commit :update_agent_load_config, on: [:create, :update], unless: :via_ws_migration_tool?
  after_commit :enqueue_ia_worker_if_group_changed_by_supervisor, on: :update
  after_save :clear_memoized_non_filterable_data

  after_update :nullify_associations, :propagate_workspace_update, if: :saved_change_to_workspace_id?
  after_update_for_account :revoke_sharer_access, mode: :msp, if: :saved_change_to_workspace_id?

  after_update :detach_problems, if: :should_detach_problems?

  handle_xla_operations policy_config: ::Ticket::XlaPolicyConfig,
                        if: -> { Account.current.itsm_ticket_xla_policy? }
  central_publishable central_target: :ticket, blueprint: ::Ticket::TicketBlueprint
  webhook_publishable blueprint: ::Ticket::TicketBlueprint, view: :public_show_workato, on: [:create, :update]

  after_commit :clear_central_changes_after_push
  after_commit :clear_esign_requests, on: [:update, :destroy]
  after_commit :unset_detected_language, on: [:update]
  after_commit :clear_response_suggester_cache, on: :update, if: :clear_response_suggester_cache?
  after_commit :clear_generated_resolution_notes_cache, on: :update, if: :subject_or_description_changed?
  after_commit :enqueue_survey_matching_process, on: [:create, :update], if: :process_survey_required?
  after_commit :detect_language, on: [:create, :update]
  after_commit :handle_create_callbacks_for_email_ticket, on: :create, if: :email_message_id_present?
  after_commit :handle_update_callbacks_for_email_ticket, on: :update, if: :email_message_id_present?
  # This variable contains fields that are not supported for SLA calcution but supported for business hour calculation
  end
  DUEBY_CALCULATION_FIELDS = %w(priority)

  COL_NAME_TO_HUMAN_READ_MAP = {
    ::Helpdesk::SchemaLessTicket.planned_effort => :planned_effort,
    ::Helpdesk::SchemaLessTicket.planned_start_date_column => :planned_start_date,
    ::Helpdesk::SchemaLessTicket.planned_end_date_column => :planned_end_date,
    :frDueBy => :fr_due_by}

  private_constant :COL_NAME_TO_HUMAN_READ_MAP

  # Callbacks will be executed in the order in which they have been included.
  # Included rabbitmq callbacks at the last

  def unset_detected_language
    return unless account.freddy_translations_enabled?
    return unless subject_or_description_changed?
    update_ticket_lang(nil)
  end

  def email_message_id_present?
    header_info[:message_ids].to_a.first.present?
  end

  def handle_create_callbacks_for_email_ticket
    Tickets::EmailTicketCallbackService.call(self, :create)
  end

  def handle_update_callbacks_for_email_ticket
    Tickets::EmailTicketCallbackService.call(self, :update)
  end

  def subject_or_description_changed?
    @model_changes.key?(:subject) || @model_changes.key?(:description)
  end

  def user_present_and_not_mi?
    user_present? && !major_incident?
  end

  def set_default_values
    cached_status = account.ticket_status_objects_by_key[self.status]
    if cached_status.nil? || cached_status.try(:deleted?)
        self.status = ::Ticket::TicketField::TicketStatus::OPEN
    end
    self.source = ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal] if self.source == 0
    self.ticket_type = nil if self.ticket_type.blank?
    self.subject ||= ''
    self.group_id ||= email_config&.group_id if auto_assign_group_from_email_config_enabled?
    self.priority ||= ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
  end

  def set_email_config_group_id
    self.group_id ||= email_config&.group_id
  end

  def set_default_ticket_body
    Rails.logger.info("set_default_ticket_body called for ticket:#{self.id} account:#{self.account_id} uuid:#{Thread.current[:message_uuid]}")
    build_ticket_body(description_html: self.description_html, description: self.description)
  end

  def save_ticket_states
    self.ticket_states ||= Helpdesk::TicketState.new
    ticket_states.account_id = account_id
    ticket_states.assigned_at ||= Time.zone.now if responder_id
    ticket_states.first_assigned_at ||= Time.zone.now if responder_id
    ticket_states.pending_since ||= Time.zone.now if (status == ::Ticket::TicketField::TicketStatus::PENDING)
    ticket_states.set_resolved_at_state if ((status == ::Ticket::TicketField::TicketStatus::RESOLVED) and ticket_states.resolved_at.nil?)
    ticket_states.set_closed_at_state if (status == ::Ticket::TicketField::TicketStatus::CLOSED)
    ticket_states.status_updated_at ||= Time.zone.now
    ticket_states.sla_timer_stopped_at ||= Time.zone.now if (ticket_status.stop_sla_timer?)
  end

  def update_ticket_states
    # escalation should be sent till the time agent is first assigned to the ticket for every group updation of the ticket.
    time_zone_now
    apply_group_and_responder_changes
    apply_status_changes if @model_changes.key?(:status)
    # Only persist when sla_violated becomes false; when true, SLA worker will set it
    set_sla_violation_flag if ticket_states.sla_violated && !resolution_sla_violated?
    update_reports_hash
    ticket_states.save
  end

  def apply_group_and_responder_changes
    ticket_states.group_escalated = false if @model_changes.key?(:group_id)
    return unless @model_changes.key?(:responder_id)

    ticket_states.assigned_at = Time.zone.now if responder
    ticket_states.first_assigned_at = Time.zone.now if @model_changes[:responder_id][0].nil? && responder
  end

  def apply_status_changes
    apply_reopen_or_resolved_states if reopened_now? || closed_to_resolved_now?
    ticket_states.pending_since = (status == ::Ticket::TicketField::TicketStatus::PENDING) ? Time.zone.now : nil
    ticket_states.set_resolved_at_state if status == ::Ticket::TicketField::TicketStatus::RESOLVED
    ticket_states.set_closed_at_state if closed?
    ticket_states.status_updated_at = Time.zone.now
    update_sla_timer_stopped_state
  end

  def apply_reopen_or_resolved_states
    ticket_states.opened_at = Time.zone.now if reopened_now?
    ticket_states.reset_tkt_states
  end

  def update_sla_timer_stopped_state
    if ticket_status.stop_sla_timer
      ticket_states.sla_timer_stopped_at ||= Time.zone.now
    else
      ticket_states.sla_timer_stopped_at = nil
    end
  end

  def update_agent_load_config
    return unless @model_changes.key?(:responder_id) && responder && Account.current.route_iq_enabled?
    args = { user_id: responder.id, module_name: UserLoadConfig.module_names[:ticket], last_assigned_at: ticket_states.assigned_at, skip_association_update: !Account.current.route_iq_enabled? }
    SidekiqWorker.enqueue(Agents::LastAssignedUpdateWorker, args)
  end

  def enqueue_ia_worker_if_group_changed_by_supervisor
    return unless RequestStore.store[:supervisor_execution] && saved_change_to_group_id? && Account.current.route_iq_enabled? && Account.current.itsm_irp_group_trigger?
    Workflow::IntelligentAssignmentEnqueuer.new(entity: self, user: nil).call
  end

  def refresh_display_id # by Shan temp
      self.display_id = Helpdesk::Ticket.find_by(id: id).display_id  if display_id.nil? # by Shan hack need to revisit about self as well.
  end

  def create_meta_note
      # Added for storing metadata from MobiHelp
      if meta_data.present?
        meta_note = self.notes.build(
          :note_body_attributes => {:body => meta_data.map { |k, v| "#{k}: #{v}" }.join("\n")},
          :private => true,
          :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'],
          :account_id => self.account.id,
          :user_id => self.requester.id
        ) 
        meta_note.save_note
      end
  end

  def add_created_by_meta
    return unless User.current and (User.current.id != requester.id)
    meta_info = { "created_by" => User.current.id, "time" => Time.zone.now }
    if meta_data.blank?
      self.meta_data = meta_info
    elsif meta_data.is_a?(Hash)
      meta_data.merge!(meta_info)
    end
  end

  def pass_thro_biz_rules
    return if Account.current.workflow_enabled? || Account.current.dispatcher_observer_disabled?
    Helpdesk::Dispatcher.enqueue({ ticket_id: self.id, is_webhook: freshdesk_webhook?, user_id: User.current.try(:id)}) 
  end

  def assign_tickets_to_agents
    #Return if ticket doesn't have group RR enabled or has an agent assigned to it and belongs to the ticket's group
    # Or Oncall ticket
    skip_round_robin = spam? || deleted? || group_id.nil? || !group.try(:round_robin_enabled?) || oncall_ticket?
    Rails.logger.info(" In assign_tickets_to_agents : assign_through_round_robin? : spam : #{spam?} , deleted : #{deleted?} , group_id: #{group_id} :: #{group_id.nil?} , round robin enabled : #{group.try(:round_robin_enabled?)} , oncall_ticket : #{oncall_ticket?} ,  responder_id #{responder_id} : responder #{responder.inspect}  account_id : #{Account.current.id} ")
    return if skip_round_robin
    responder_exists_in_group = responder_id && responder && responder.agent_groups.where(observer: false).pluck(:group_id).include?(group_id)
    Rails.logger.info("In assign_tickets_to_agents - responder part of the ticket agent group? - #{responder_exists_in_group}, account_id : #{Account.current.id}")
    return if responder_exists_in_group
    schedule_round_robin_for_agents

  end 

  def schedule_round_robin_for_agents
    # For MSP accounts, we need to find an agent with workspace access
    next_agent = group.next_available_agent(workspace)
    Rails.logger.info("In schedule_round_robin_for_agents : Next agent :: #{next_agent.inspect} account_id : #{Account.current.id} ")
    return if next_agent.nil? #There is no agent available to assign ticket.
    self.responder_id = next_agent.user_id
    @model_changes ||= {}
    @model_changes[:auto_assign_rr] = { agent_id: responder_id, group_id: group.id }
  end

  def check_rules current_user
    rules_matched = false
    cascade_dispatcher = account.features_included?(:cascade_dispatchr)

    account.va_rules.each do |vr|
      is_a_match = vr.pass_through(self,nil,current_user)
      rules_matched = true if is_a_match
      next if cascade_dispatcher
      return rules_matched if rules_matched
    end
    rules_matched
  end

  def stop_timesheet_timers
    if @model_changes.key?(:status) && [::Ticket::TicketField::TicketStatus::RESOLVED, ::Ticket::TicketField::TicketStatus::CLOSED].include?(status)
      # To-Do, need to handle the marketplace integrations for time tracking service.
      tt_handle_stop_time_entry_timers and return if Account.current.advanced_time_tracking?
       running_time_sheets.each{|timer| 
        timer.stop_timer 
        Integrations::TimeSheetsSync.update(timer, User.current)
       }
    end
   end

  def update_message_id
    # TODO: Clean up this method while cleaning up esm_ws_email_collab_v1
    (self.header_info[:message_ids] || []).each do |parent_message|
      message_key = Redis::RedisKeys.multi_key(:email_ticket_id, account_id, parent_message)
      deleted ? remove_others_redis_key(message_key) : set_others_redis_key(message_key,"#{self.display_id}:#{parent_message}",86400*7)
    end
  end

  def unacknowledge
    schema_less_ticket.acknowledged_by_id = nil
    ticket_states.acknowledged_at = nil
  end

  def set_acknowledged_time
    ticket_states.acknowledged_at = Time.zone.now
  end

  #SLA Related changes..

  def set_sla_policy
    return if ((!(changed_condition? || self.sla_policy.nil? || self.sla_policy.deleted?)) || (!(ticket_type_changed? && ticket_type_was.present?) && loaner_service_request?))

    default_sla_policy = via_ws_migration_tool? ? ws_migration_cache.try(:[], :default_sla_policy) : workspace.sla_policies.ticket_default
    unless account.features_included?(:customer_slas)
      self.sla_policy ||= default_sla_policy
      return
    end

    new_match = nil
    Workspace.ws_execution_rules_order(workspace.sla_policies.ticket.non_default.active).each do |sp|
      if sp.matches? self
        new_match = sp
        break
      end
    end

    self.sla_policy = (new_match || default_sla_policy)
    if (self.new_record? || (self.schema_less_ticket.sla_policy_id_changed?)) && !manual_sla? && !self.ticket_status.stop_sla_timer
      @model_changes.update({
        :sla_policy_id => [nil,sla_policy_id]
      })
    end
    self
  end

  def set_bh_policy
    return if !Account.current.itsm_new_dueby_condition? || manual_sla? || !BusinessCalendar.sla_in_business_hours?(self)
    self.business_calendar_id = BusinessCalendar.matching_calendar(self).id
  end

  def changed_condition?
    group_id_changed? || source_changed? || ticket_type_changed?
  end

  def update_dueby
    return if !condition_for_dueby? && !lsr_type_change?
    BusinessCalendar.execute(group, self, Account.current.itsm_new_dueby_condition?) { update_dueby_on_new_sla_algorithm }
    @model_changes.update({ sla_policy_id: [nil, sla_policy_id] }) if off_to_on_status || schema_less_ticket.sla_policy_id_changed?
    @model_changes.update({ business_calendar_id: business_calendar_id }) if (off_to_on_status && business_calendar_id.present?) || schema_less_ticket.business_calendar_id_changed?
  end

  def update_dueby_on_new_sla_algorithm
    sla_detail = if via_ws_migration_tool?
                   schema_less_ticket.sla_policy.sla_details.detect { |detail| detail.priority == priority }
                 else
                   sla_policy.sla_details.where(priority: priority).first
    end
    set_dueby(sla_detail)
  end
  #end of SLA

  def set_account_time_zone  
    self.account.make_current
    Time.zone = self.account.time_zone    
  end
 
  def set_user_time_zone 
    Time.zone = User.current.time_zone  
  end

  def update_resolution_time_by_bhrs
    self.ticket_states ||= Helpdesk::TicketState.new
    ticket_states.resolution_time_updated_at = Time.zone.now
    if self.ticket_states.sla_timer_stopped_at.nil? && !self.new_record?
      Rails.logger.info "Updating ticket's resolution_time_by_bhrs, ticket_states: #{ticket_states}, prev updated_at: #{ticket_states.resolution_time_updated_at_was}, current updated_at: #{ticket_states.resolution_time_updated_at}, self.ticket_states.sla_timer_stopped_at: #{ticket_states.sla_timer_stopped_at}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
      change_resolution_time_by_bhrs(ticket_states.resolution_time_updated_at_was, ticket_states.resolution_time_updated_at)
    end
  end

  def loaner_service_request?
    return @lsr if defined?(@lsr)
    return @lsr = false unless account.service_catalog_enabled?
    @loaner_item = requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).first if service_request? || TicketConstants.request_ticket_type?(ticket_type_was)
    @lsr = @loaner_item.try(:loaned?) 
  end

  def get_requested_loaner_item
    @loaner_item ||= requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).first
    @lsr ||=  @loaner_item.try(:loaned?)
    @loaner_item if @lsr
  end

  def set_lsr_details(from_date = nil)
      RequestStore.store[TicketConstants::ASSOCIATE_CI_TO_TICKET] = true
      self.due_by = self.frDueBy = (from_date || self.get_requested_loaner_item.from_date)
      self.sla_policy = (workspace.sla_policies.ticket_default)
      self.isescalated = self.fr_escalated = self.manual_dueby = true
      self.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
  end

  def change_resolution_time_by_bhrs(from_time, to_time)
    Rails.logger.info "Called change_resolution_time_by_bhrs, from_time: #{from_time}, to_time: #{to_time}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
    from_time ||= created_at || to_time # when resolution_time_updated_at_was is empty, we use resolution_time_updated_at
    priority_for_sla_calc = self.priority_changed? ? self.priority_was : self.priority
    sla_policy = schema_less_ticket.sla_policy_id_changed? ? account.sla_policies.ticket.find_by(id: schema_less_ticket.sla_policy_id_was) : self.sla_policy
    sla_policy ||= via_ws_migration_tool? ? ws_migration_cache.try(:[], :default_sla_policy) : workspace.sla_policies.ticket_default
    sla_detail = sla_policy.sla_details.where(priority: priority_for_sla_calc).first
    if sla_detail.override_bhrs
      updated_time = (to_time - from_time).round() rescue 0
    else
      group = group_id_changed? ? Account.current.groups_from_cache.detect { |cached_grp| cached_grp.id == group_id_was } : self.group
      BusinessCalendar.execute(group, self) do
        business_calendar_config = (schema_less_ticket.business_calendar_id_changed? && schema_less_ticket.business_calendar_id_was.present?) ? Account.current.all_business_calendars.find(schema_less_ticket.business_calendar_id_was) : business_hour
        updated_time = self.ticket_states.business_hrs_calculation(from_time, to_time, business_calendar_config)
      end
    end
    updated_time ||= 0
    Rails.logger.info "Updated resolution_time_by_bhrs: #{self.ticket_states.resolution_time_by_bhrs.to_i + updated_time}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
    self.ticket_states.resolution_time_by_bhrs = self.ticket_states.resolution_time_by_bhrs.to_i + updated_time
  end

	def just_push_to_central
		collect_model_changes
    push_to_central_v2
	end

  def push_to_central_v2(params = collect_properties_v2)
    unless destroyed?
      action_time = event_info(central_v2_operation)
      params[:event_info].merge!(action_time)
      params[:event_info].merge!({load_only_helpdesk_ticket: true}) if @central_changes && @central_changes.except(:updated_at).empty?
      # when event is triggered via workspace migration tool
      params[:actor_payload].merge!({triggered_from: DataMigrationConstants::CENTRAL_EVENT_SOURCES[:migration_tools]}) if via_ws_migration_tool?
      params[:actor_payload][:initiated_by] = initiated_by if initiated_by
      #logger for testing need to be removed before deploying
      # Rails.logger.info("Push to central for ticket:#{self.id}  account:#{self.account_id} uuid:#{Thread.current[:message_uuid]} action time #{action_time}")
    end
    super(params)
  end

  def push_payload_with_only_updated_at?
    result = MemoizeUntil.min(:ticket_payload_with_only_updated_at) do
      BaseRedis.get_key(Redis::RedisKeys::GLOBAL_UPDATED_AT_PRESENT_AT_CENTRAL_KEY)
    end
    result || BaseRedis.get_key(Redis::RedisKeys::ACCOUNT_UPDATED_AT_PRESENT_AT_CENTRAL_KEY % {account_id: Account.current.id})
  end

  def push_to_central_v2?
    if central_v2_operation.eql?(:update)
      return false if @central_changes.nil?
      if @central_changes.except(:updated_at).empty?
        # Pushing the Ticket sync payload to update the updated_at fields in search
        push_central_payload = send_and_set && push_payload_with_only_updated_at?
        push_ticket_sync unless push_central_payload
        Rails.logger.info("Ticket model changes with only updated at info for account - #{Account.current.id}, send_and_set - #{!!send_and_set}")
        return push_central_payload
      end
      return true
    end
    true
  end

  def push_ticket_sync
    return if BaseRedis.get_key(Redis::RedisKeys::BLOCK_TICKET_SYNC_PAYLOAD)
    push_to_central_v2(collect_properties_v2({payload_type: 'ticket_sync', re_sync: true}))
  end

  def push_ticket_to_route_iq
    push_to_central_v2(collect_properties_v2({payload_type: IntelligentAssignment::Public::Constants::SYNC_PAYLOAD_TYPES[:ticket]}))
  end

  def clear_response_suggester_cache
    # Response suggester cache is maintained at the user level. To manage this, we store user IDs in a separate Redis key. This allows us to clear all user-level caches efficiently when the subject or description is edited.
    cached_user_ids = BaseRedis.smembers(format_redis_key(:response_suggester_user_ids))
    cached_user_ids.each { |user_id| $redis_others.del(format_redis_key(:response_suggester, user_id: user_id)) }
    keys = Ticket::FreddyTicketConstants::INTENT_BASED_KEYS
    keys.each { |key| $redis_others.del(format_redis_key(key)) }
    BaseRedis.del(format_redis_key(:response_suggester_user_ids))
  end

  def format_redis_key(key, user_id: nil)
    Ticket::FreddyTicketConstants::REDIS_KEYS[key] % { account_id: Account.current.id, ticket_display_id: display_id, user_id: user_id }
  end

  def clear_response_suggester_cache?
    subject_or_description_changed? || @model_changes.key?(:workspace_id)
  end

  def clear_generated_resolution_notes_cache
    BaseRedis.del(format_redis_key(:ticket_resolution_notes))
  end

  def check_model_changes?
    true
  end

  def offboarding_ticket?
    account.features_included?(:offboarding) && offboarding?
  end

  def onboarding_ticket?
    account.features_included?(:employee_onboarding) && onboarding?
  end

  def mi_to_inc?
    @model_changes[:ticket_type] && @model_changes[:ticket_type].first.eql?(TicketConstants::MAJOR_INCIDENT) && @model_changes[:ticket_type].last.eql?(TicketConstants::INCIDENT)
  end

  def set_sla_violation_flags(**options)
    begin
      set_fr_response_sla_violated_flag
      set_sla_violation_flag

      options[:sneaky_save] && ticket_states.changes.present? && ticket_states.update_columns(fr_response_sla_violated: ticket_states.fr_response_sla_violated, sla_violated: ticket_states.sla_violated)
      options[:manual_workflow_trigger] && model_changes.present? && trigger_system_workflow_event(**options)
    rescue => e
      Rails.logger.info("Error in setting SLA violation flag for Ticket ID: #{id} - #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def set_fr_response_sla_violated_flag
    ticket_states.fr_response_sla_violated = frDueBy.present? && ((ticket_states.first_response_time || Time.zone.now) > frDueBy)

    @model_changes ||= {}
    @model_changes[:fr_response_sla_violated] = ticket_states.fr_response_sla_violated if ticket_states.fr_response_sla_violated_changed? && ticket_states.changes[:fr_response_sla_violated][1]
  end

  def set_sla_violation_flag
    ticket_states.sla_violated = resolution_sla_violated?

    @model_changes ||= {}
    @model_changes[:sla_violated] = ticket_states.sla_violated if ticket_states.sla_violated_changed? && ticket_states.changes[:sla_violated][1]
  end

  private

  delegate :active?, to: :workspace, prefix: true

  def should_detach_problems?
    ticket_type_changed_to_service_incident? || deleted
  end

  # retain the last calculated state if over due
  def sla_dueby_v2?
    return @sla_dueby_v2 if defined?(@sla_dueby_v2)
    @sla_dueby_v2 = !(priority_changed? || schema_less_ticket.sla_policy_id_changed?)
  end

  def send_freddy_feedback
    return unless @freddy_trace_id
    ServiceBot::Freddy::Feedback.new(trace_id: @freddy_trace_id, property: :ticket_created, params: feedback_params).call
  end

  def feedback_params
    { ticket_id: id, is_helpful: @is_helpful, event_source: @event_source, conversation_id: @conversation_id }
  end

  # Update alerts when ticket is created, updated or destroyed
  def update_alerts
    Ams::UpdateTicketAlertsService.new(self).call
  end

  def detach_changes
    associated_changes = changes_attribute_for_getter
    return if associated_changes.blank?
    Itil::MultiAssociationService.call(base_item: self, associated_items: associated_changes, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], action: :unlink)
  end

  def can_detect_language?
    account.freddy_translations_enabled? && ticket_lang.nil? && copilot_agent?
  end

  def copilot_agent?
    previous_changes.key?(:responder_id) && responder&.co_pilot_user?
  end

  def detach_change_causes
    associated_change_causes = change_causes_attribute_for_getter
    return if associated_change_causes.blank?
    Itil::MultiAssociationService.call(base_item: self, associated_items: associated_change_causes, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change_cause], action: :unlink)
  end

  def detach_problems
    associated_problems = problems_attribute_for_getter
    return if associated_problems.blank?
    Itil::MultiAssociationService.call(base_item: self, associated_items: associated_problems, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
  end

  def detach_journey_requests
    return unless Account.current.journeys_enabled?
    associated_journey_requests = journey_requests_attribute_for_getter
    return if associated_journey_requests.blank?
    Itil::MultiAssociationService.call(base_item: self, associated_items: associated_journey_requests, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:journey_request], action: :unlink)
  end

  def get_max_display_id(column)
    self.account.get_max_display_id
  end

  def subject_length
    if self.subject_changed? && self.subject.length > 255
      self.subject = self.subject.truncate(255)
    end
  end

  def collect_model_changes
    begin
      super()
      @central_changes.delete(:due_by) if hide_dueby_activity?
      @central_changes[:sla_paused] = [::Enrichment::Constant::DONT_CARE_VALUE, true] if ticket_status.stop_sla_timer && @central_changes[:status] && !manual_sla? && ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.exclude?(status)
      @central_changes.key?(:fr_escalated) && collect_sla_escalated_changes(:fr_escalated)
      @central_changes.key?(:isescalated) && collect_sla_escalated_changes(:isescalated)
      if @central_changes.key?(:due_by)
        if manual_sla?
          @central_changes[:boolean_tc03] =  [nil, true]
        else
          @central_changes[:misc_changes] ||= {}
          @central_changes[:misc_changes][:system_user_id] = Account.current.system_user_from_cache.id
        end
      end
      if @actor && ::Helpdesk::Ticket::AUTOMATION_NAME_BY_TYPES.include?(@actor.type) && @central_changes[:misc_changes].blank?
        @central_changes[:misc_changes] ||= {}
        @central_changes[:misc_changes][:system_user_id] = Account.current.system_user_from_cache.id
      end
      @central_changes.merge!({business_calendar_id: business_calendar_id, business_calendar_name: business_hour&.name, business_calendar_workspace_id: business_hour&.workspace_id}) if @central_changes.key?(:business_calendar_id)
      @central_changes[:sla_policy_id] = [nil, sla_policy.id] if @central_changes.key?(:sla_policy_id)
      @central_changes.merge!({itil_ticket_changes: itil_ticket.changes }) if itil_ticket&.changes.present?
      if instance_variable_defined?(:@split_ticket_properties)
        @split_ticket_properties[:name] = Helpdesk::HtmlSanitizer.plain(@split_ticket_properties[:name])
        @central_changes.merge!({split_ticket_properties: @split_ticket_properties})
      end
      if instance_variable_defined?(:@merge_ticket_properties)
        @merge_ticket_properties[:tickets].map do |each_ticket|
          each_ticket[:name] = Helpdesk::HtmlSanitizer.plain(each_ticket[:name])
        end
        @central_changes.merge!({merge_ticket_properties: @merge_ticket_properties})
      end

      if transaction_include_any_action?([:create])
        @central_changes[:priority] = [nil, self.priority]
        @central_changes[:priority_name] = [Enrichment::Constant::NONE, priority_name]

        @central_changes[:urgency] = [nil, urgency]
        @central_changes[:urgency_name] = [Enrichment::Constant::NONE, urgency_name]

        @central_changes[:impact] = [nil, impact]
        @central_changes[:impact_name] = [Enrichment::Constant::NONE, impact_name]

        if (User.current != requester) || service_request?
          @central_changes[:requested_for] = {
            id: self.requester_id,
            name: requester_name,
            old_id: nil,
            old_name: Enrichment::Constant::NONE
          }
        end
        @central_changes[:workspace_id] = [nil, workspace_id] if !@central_changes.key?(:workspace_id)
        @central_changes[:created_by] = [nil, created_by] if Account.current.created_by_field? && !@central_changes.key?(:created_by)
      elsif @central_changes.has_key?(:requester_id) && !self.new_record?
        requesters = User.where(id: @central_changes[:requester_id], account_id: account_id).index_by(&:id)
        old_requester_name = requesters[@central_changes[:requester_id][0]]&.name
        new_requester_name = requesters[@central_changes[:requester_id][1]]&.name
        @central_changes[:requested_for] = {
          id: self.requester_id,
          name: new_requester_name,
          old_id: @central_changes[:requester_id][0],
          old_name: old_requester_name
        }
      end

      central_ticket_fields_changes = {}
      central_ticket_fields_changes.merge!(@central_changes[:flexifield_changes].select { |key, _value| key.start_with?('ff') }) if @central_changes.key?(:flexifield_changes)
      if (non_filterable_tf_data = @central_changes.delete(:non_filterable_tf_changes)).present?
        central_ticket_fields_changes.merge!(non_filterable_tf_data)
      end
      if (ms_data = @central_changes.delete(:multi_select_changes)).present?
        central_ticket_fields_changes.merge!(ms_data)
      end
      if (lookup_field_data = @central_changes.delete(:additional_data_changes)).present?
        central_ticket_fields_changes.merge!(lookup_field_data)
      end
      filtered_fields = workspace.all_ticket_custom_fields.select { |field| central_ticket_fields_changes.key?(field.column_name || field.prefered_ff_col) }
      if filtered_fields.present?
        @hash_init = true
        @central_changes[:custom_fields] = []
      end
      filtered_fields.each do |ticket_field|
        field_column = ticket_field.column_name || ticket_field.prefered_ff_col
        next if ticket_field.field_type.eql?('custom_checkbox') && central_ticket_fields_changes[field_column].last == false && central_ticket_fields_changes[field_column].first.nil?
        next if ticket_field.field_type.eql?('custom_date') && central_ticket_fields_changes[field_column].first == central_ticket_fields_changes[field_column].last
        if ticket_field.is_a?(Helpdesk::TicketField)
          if ticket_field.multi_select_field?
            multiselect_central_changes(ticket_field, ms_data[field_column]) if ms_data && ms_data[field_column].present?
            next
          elsif ticket_field.all_lookup_field?
            field_data = ms_data[field_column] if ticket_field.multi_lookup_field? && ms_data && ms_data[field_column].present?
            field_data = lookup_field_data[field_column] if ticket_field.lookup_field? && lookup_field_data && lookup_field_data[field_column].present?
            lookup_field_central_changes(ticket_field, field_data) if field_data.present?
            next
          end
        end

        field_old_value = central_ticket_fields_changes[field_column].first.to_s.presence || Enrichment::Constant::NONE
        field_value = central_ticket_fields_changes[field_column].last.to_s.presence || Enrichment::Constant::NONE
        if ticket_field.try(:date_only?)
          field_old_value = Date.strptime(field_old_value) rescue field_old_value
          field_value = Date.strptime(field_value) rescue field_value
        end

        custom_field_hash = { id: ticket_field.id, name: ticket_field.label, value: [field_old_value, field_value] }
        custom_field_hash[:nullified] = true if central_ticket_fields_changes[field_column].last.blank?
        @central_changes[:custom_fields].push(custom_field_hash)
      end
      lookup_field_values_central('ticket') if @lookup_field_changes.present? && @data_source_values.present?
      @central_changes.delete(:custom_fields) if @central_changes[:custom_fields].try(:empty?)

      if @central_changes.has_key?(:sla_policy_id)
        @central_changes.merge!({sla_policy_name: sla_policy.name, sla_workspace_id: sla_policy.workspace_id})
      end
      if @central_changes.has_key?(TicketConstants::DEPARTMENT_ID_COLUMN)
        @central_changes[:department_id] = @central_changes.delete(TicketConstants::DEPARTMENT_ID_COLUMN)
        departments = Itil::Department.where(id: @central_changes[:department_id], account_id: account_id).index_by(&:id)
        old_department_name = departments[@central_changes[:department_id][0]]&.name || Enrichment::Constant::NONE
        new_department_name = departments[@central_changes[:department_id][1]]&.name || Enrichment::Constant::NONE
        @central_changes[:department_name] = [old_department_name, new_department_name]
      end
      if @central_changes.has_key?(:responder_id)
        responders = User.technicians.where(id: @central_changes[:responder_id], account_id: account_id).index_by(&:id)
        old_responder_name = responders[@central_changes[:responder_id][0]]&.name || 'No Agent'
        new_responder_name = responders[@central_changes[:responder_id][1]]&.name || 'No Agent'
        @central_changes[:responder_name] = [old_responder_name, new_responder_name]
        # auto-assign changes are not captured in activities, hence adding these changes to system.
        # sample data hash, when multiple workflows executed and agents assigned via round robin.
        # [ {:id=>1, :name=>"test Automator 1", :workspace_id=>nil, :properties=>{:current_event_name=>"Ticket is raised "}, :changes=>{:group=>{:id=>151, :name=>"Capacity Management Team"}}},
        #   {:id=>2, :name=>"test automator 2", :workspace_id=>nil, :properties=>{:current_event_name=>"Ticket is raised "}, :changes=>{:group=>{:id=>147, :name=>"Change Team"}}},
        #   {:id=>3, :name=>"test automator 3", :workspace_id=>nil, :properties=>{:current_event_name=>"Ticket is raised "}, :changes=>{:group=>{:id=>151, :name=>"Capacity Management Team"}}}], :auto_assign_rr=>{:agent_id=>86, :group_id=>151}, :group_id=>[nil, 151], :responder_id=>[nil, 86]
        if @central_changes.dig(:auto_assign_rr, :agent_id).eql?(responder_id.to_i)
          @central_changes[:system_changes] ||= []
          @central_changes[:system_changes] << {changes: {}} if @central_changes[:system_changes].first.nil?
          rr_assignment = @central_changes.delete(:auto_assign_rr)
          sys_activity_index = @central_changes[:system_changes].each_index.select { |i| @central_changes[:system_changes][i].dig(:changes, :group, :id).eql?(rr_assignment[:group_id]) }.last.to_i
          @central_changes[:system_changes][sys_activity_index].deep_merge!({ changes: { assigned_to_agent: { id: @central_changes[:responder_id].last, name: @central_changes[:responder_name][1], auto_assign: true} } })
        end
      end
      Ticket::CentralChangesUtility.add_assignment_via_route_service( @central_changes, schema_less_ticket.assignment_policy) if assigned_via_route_service
      if @central_changes.has_key?(:status)
        statuses = Helpdesk::TicketStatus.where(status_id: @central_changes[:status], account_id: account_id).index_by(&:status_id)
        old_status_name = statuses[@central_changes[:status][0]]&.name
        new_status_name = statuses[@central_changes[:status][1]]&.name
        @central_changes[:status_name] = [old_status_name, new_status_name]
      end

      if @central_changes.key?(:workspace_id)
        old_workspace_name = if transaction_include_any_action?([:create]) || @central_changes[:workspace_id][0].nil?
          Enrichment::Constant::NONE
        else
          Workspace.current_workspace(@central_changes[:workspace_id][0])&.name
        end
        new_workspace_name = @central_changes[:workspace_id][1].nil? ? Enrichment::Constant::NONE : Workspace.current_workspace(@central_changes[:workspace_id][1])&.name
        @central_changes[:workspace_name] = [old_workspace_name, new_workspace_name]
      end

      if @central_changes.has_key?(:priority)
        old_priority_name = TicketConstants::PRIORITY_NAMES_BY_KEY[@central_changes[:priority][0]] || Enrichment::Constant::NONE
        @central_changes[:priority_name] = [old_priority_name, priority_name]
      end

      if @central_changes.has_key?(:source)
        old_source_name = Helpdesk::TicketSource.sources_key_by_name(account)[@central_changes[:source][0]]
        old_source_name = Enrichment::Constant::NONE if old_source_name.nil?
        @central_changes[:source_name] = [old_source_name, source_name]
      end

      if @central_changes.has_key?(:urgency)
        old_urgency_name = TicketConstants::URGENCY_NAMES_BY_KEY[@central_changes[:urgency][0]] || Enrichment::Constant::NONE
        @central_changes[:urgency_name] = [old_urgency_name, urgency_name]
      end

      if @central_changes.has_key?(:impact)
        old_impact_name = TicketConstants::IMPACT_NAMES_BY_KEY[@central_changes[:impact][0]] || Enrichment::Constant::NONE
        @central_changes[:impact_name] = [old_impact_name, impact_name]
      end
      if @central_changes.has_key?(:group_id)
        groups = Group.where(id: @central_changes[:group_id], account_id: account_id).index_by(&:id)
        old_group_name = groups[@central_changes[:group_id][0]]&.name || Enrichment::Constant::NONE
        new_group_name = groups[@central_changes[:group_id][1]]&.name || Enrichment::Constant::NONE
        @central_changes[:group_name] = [old_group_name, new_group_name]
        @central_changes.merge!({group_workspace_id: group.workspace_id }) if group.present?
      end

      if transaction_include_any_action?([:create]) and User.current.nil? and @central_changes.has_key?(:responder_id) and @central_changes[:source].try(:last) == TicketConstants::SOURCE_KEYS_BY_TOKEN[:slack] #This check is only for tickets created via slack
        @actor = Enrichment::Actor.new({
          type: ::Helpdesk::Ticket::USER_TYPE,
          id: responder.id,
          name: responder.name
        })
      elsif transaction_include_any_action?([:create]) and User.current.nil?
        @actor = Enrichment::Actor.new({
          type: ::Helpdesk::Ticket::USER_TYPE,
          id: requester.id,
          name: requester.name
        })
      end
      # planning concern is included in schema_less_ticket, so human_readable_planned_effort_in_model_changes
      # isn't available here for direct manipulation of @central_changes
      # also, we use a different column for tickets as opposed to the other modules
      if @central_changes.key?(Helpdesk::SchemaLessTicket.planned_effort)
        @central_changes[Helpdesk::SchemaLessTicket.planned_effort][0] = schema_less_ticket.minutes_to_duration(@central_changes.dig(Helpdesk::SchemaLessTicket.planned_effort, 0))
        @central_changes[Helpdesk::SchemaLessTicket.planned_effort][1] = schema_less_ticket.minutes_to_duration(@central_changes.dig(Helpdesk::SchemaLessTicket.planned_effort, 1))
      end
      @central_changes[:catalog_requested_item_added] = [::Enrichment::Constant::DONT_CARE_VALUE, true] if catalog_requested_item_added
      @central_changes[:catalog_requested_item_removed] = [::Enrichment::Constant::DONT_CARE_VALUE, true] if catalog_requested_item_removed
      @central_changes[:wf_event_id] = @central_changes.delete(:long_tc09) if @central_changes[:long_tc09].present?
      @central_changes
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
      Rails.logger.error("Error in collecting central changes for ticket id: #{id}, error: #{e.message}, backtrace: #{e.backtrace.join("\n")}")
    end
  end 

  def collect_model_changes_for_webhook
    super
    @central_changes_for_webhook[:description] = [::Enrichment::Constant::DONT_CARE_VALUE, ::Enrichment::Constant::MODIFIED_FIELD] if @central_changes_for_webhook.key?(:description)
    convert_col_name_to_human_read_map_in_webhook_payload(COL_NAME_TO_HUMAN_READ_MAP)
  end

  def clear_central_changes_after_push
    [:@central_changes, :@merge_ticket_properties, :@lookup_field_changes, :@split_ticket_properties, :@data_source_values, :@actor].each do |variable|
      remove_instance_variable(variable) if instance_variable_defined?(variable)
    end
  end

  def collect_sla_escalated_changes(key)
    @central_changes[:sla_policy_id] = [nil, sla_policy.id]
    @central_changes[:system_changes] ||= []
    if key == :fr_escalated
      @central_changes[:system_changes] << { fr_notification_triggered: sla_policy.escalations.dig(:response).present? }
    else
      @central_changes[:system_changes] << { resolution_notification_triggered: sla_policy.escalations.dig(:resolution).present? }
    end
  end

  def model_changes?
    @model_changes.present?
  end

  def auto_refresh_allowed?
    account.features_included?(:auto_refresh)
  end

  #RAILS3 Hack. TODO - @model_changes is a HashWithIndifferentAccess so we dont need symbolize_keys!, 
  #but observer excpects all keys to be symbols and not strings. So doing a workaround now.
  #After Rails3, we will cleanup this part
  def update_ticket_related_changes
    @model_changes ||= {}
    @model_changes.merge!(self.changes.to_hash)
    if flexifield.present? && flexifield.changed?
      ff_changes = flexifield.changes
      ff_changes.each do |col, values|
        ff_changes[col] = values.map { |value| value&.in_time_zone('UTC'.freeze) } if workspace.ticket_date_fields_column_to_config_from_cache[col]
      end
      @model_changes.merge!(ff_changes)
      @model_changes.merge!({flexifield_changes: ff_changes})
    end
    @model_changes.merge!({description: true}) if description_changed
    if flexifield.changed? || description_changed || non_filterable_data&.model_changes.present? || multi_select_values&.model_changes.present? || additional_data&.changes.present?
      self.updated_at = Time.zone.now unless self.changed?
    end
    @model_changes[:resolution_notes] = [::Enrichment::Constant::DONT_CARE_VALUE, ::Enrichment::Constant::MODIFIED_FIELD] if resolution_notes && resolution_notes.changed?
    @model_changes.merge!(schema_less_ticket.changes) unless schema_less_ticket.nil?
    if multi_select_values
      multi_select_changes = multi_select_values.model_changes
      if multi_select_changes.present?
        @model_changes[:multi_select_changes] = multi_select_changes
        @model_changes.merge!(multi_select_changes)
      end
    end
    if non_filterable_data&.changes.present?
      non_filterable_fields_model_changes = non_filterable_data.model_changes
      @model_changes[:non_filterable_tf_changes] = non_filterable_fields_model_changes
      @model_changes.merge!(non_filterable_fields_model_changes) if non_filterable_fields_model_changes.present?
    end
    if additional_data&.changes.present?
      additional_data_changes = additional_data.changes.except('account_id')
      @model_changes[:additional_data_changes] = additional_data_changes
      @model_changes.merge!(additional_data_changes)
    end
    request_for_field_model_changes = get_request_for_field_changes # Pushing request_for changes in SR to central to capture in Activities.
    if request_for_field_model_changes.present?
      requesters = User.where(id: request_for_field_model_changes, account_id: account_id).index_by(&:id)
      old_requester_name = requesters[request_for_field_model_changes[0]]&.name
      new_requester_name = requesters[request_for_field_model_changes[1]]&.name
      @model_changes[:requested_for_name] = [old_requester_name, new_requester_name]
      @model_changes[:requested_for_id] = request_for_field_model_changes
    end
    get_skill_related_changes(schema_less_ticket.changes)
    @model_changes.symbolize_keys!
  end

  def get_request_for_field_changes
    return {} unless service_request?
    itil_ticket.changes[:requested_for].presence || itil_ticket.model_changes[:requested_for]
  end

  def get_skill_related_changes(schema_less_changes)
    return unless schema_less_changes.key?('text_tc04')

    skill_change = schema_less_changes['text_tc04']
    old_skill_id = skill_change[0]['skill_id'] || ::Enrichment::Constant::DONT_CARE_VALUE
    new_skill_id = skill_change[1]['skill_id'] || ::Enrichment::Constant::DONT_CARE_VALUE
    return if old_skill_id == new_skill_id

    @model_changes[:skill_id] = [old_skill_id, new_skill_id]
    @model_changes[:skill_name] = build_skill_name_changes(old_skill_id, new_skill_id)
  end

  def build_skill_name_changes(old_skill_id, new_skill_id)
    skills = ::SkillCore::Services::PublicInterface.load_skills([old_skill_id, new_skill_id]).index_by { |skill| skill[:id] }
    old_skill_name = skills[old_skill_id]&.dig(:name) || Enrichment::Constant::NONE
    new_skill_name = skills[new_skill_id]&.dig(:name) || Enrichment::Constant::NONE
    [old_skill_name, new_skill_name]
  end

  def detect_language
    return unless can_detect_language?
    Language::DetectAsync.new(params: detect_language_params).call
  end

  def detect_language_params
    {
      context: {
        context_type: "lang_detect",
        internal: true
      },
      messages: [
        {
          ref: {
            entity: "ticket",
            entity_id: display_id
          },
          text: "#{self.subject} #{description.to_s.strip}".gsub('&nbsp;', '').first(1000)
        }
      ]
    }
  end

  def load_ticket_status
    if !self.new_record? && status_changed?
      self.ticket_status = account.ticket_status_objects_by_key[status]
    end
  end

  def populate_requester
    return if self.requester_id.present? && self.requester_id.to_i > 0 # temp fix for valid number requested_id
    self.requester_id = nil
    unless email.blank?
      name_email = parse_email email  #changed parse_email to return a hash
      self.email = name_email[:email]
      self.name ||= name_email[:name]
      @requester_name ||= self.name # for MobiHelp
    end

    self.requester = account.all_users.find_by_an_unique_id({ 
      :email => self.email, 
      :external_id => external_id,
      :phone => phone })
    
    create_requester unless requester
    if requester_id.blank?
      errors.add(:base, I18n.t('widgets.feedback_widgets.new.invalid_email_error'))
      throw(:abort)
    end
  end

  def create_requester
    if can_add_requester?
      portal = get_portal
      language = portal.language if portal and source != ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] # Assign languages only for non-email tickets
      user_create_params = {
        email: email, # user_email changed
        external_id: external_id,
        name: name || @requester_name || external_id,
        helpdesk_agent: false,
        active: email.blank?,
        skip_freshid: ::Account.current.aloha_signup?,
        phone: phone,
        language: language
      }
      if WorkspaceStrategies::Helpers::Ticket.fetch(:assign_user_to_workspace?)
        unless workspace.active?
          errors.add(:base, CustomTranslate.by_strategy('ticket.errors.cannot_create_user_in_inactive_workspace'))
          throw(:abort)
        end
        user_create_params = user_create_params.merge(workspace_users_attributes: { workspace_id: workspace_id.to_s })
      end
      Rails.logger.info "Aloha USer created for default users: ##### #{user_create_params.inspect}"
      return handle_multiple_portals_user_creation(user_create_params) if ::Account.current.multiple_portals_itsm_enabled? && requester_portal_selection.present?

      requester = UserCreateService.new({user_params: user_create_params, portal: portal}).call

      self.requester = requester
    end
  end

  def handle_multiple_portals_user_creation(user_create_params)
    user_service_obj = UserCreateService.new({user_params: user_create_params, portal_selection: requester_portal_selection})
    requester = user_service_obj.call

    if requester.nil? && user_service_obj.portal_access_error.present?
      self.portal_access_error = user_service_obj.portal_access_error
      errors.add(:requester, user_service_obj.portal_access_error)
      throw(:abort)
    end
    self.requester = requester
  end

  def get_portal
    self.department.portal if self.department
  end

  def can_add_requester?
    email.present? || external_id.present? || phone.present?
  end

  def update_content_ids
    return if self.source != ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:email]
    header = self.header_info
    return if inline_attachments.empty? or header.nil? or header[:content_ids].blank?
    inline_attachments.each_with_index do |attach, index| 
      content_id = header[:content_ids][attach.content_file_name+"#{index}"]
      self.ticket_body.description_html = self.ticket_body.description_html.sub("cid:#{content_id}\"", attach.image_tag_contents) if content_id
    end
  end

  def assign_sender_email
    downcased_email = email&.downcase
    if downcased_email && requester.emails.include?(downcased_email)
      self.sender_email = downcased_email
    elsif self.sender_email && requester_id_changed? 
      self.sender_email = self.requester.email unless self.requester.emails.include?(self.sender_email)
    end
  end

  def assign_email_config_and_product
    if email_config && email_config.department
      self.department = email_config.department
    elsif self.department && self.department.primary_email_config
      self.email_config = self.department.primary_email_config
    end
   if !self.group_id && email_config
     self.group_id = email_config.group_id 
     assign_tickets_to_agents 
   end
  end

  def assign_email_config
    if department_id_changed?
      if(self.department && self.department.primary_email_config)
        self.email_config = self.department.primary_email_config
      elsif self.email_config
        self.email_config = nil
      end
    end
    # schema_less_ticket.save unless schema_less_ticket.changed.empty?
  end

  def fire_update_event
    fire_event(:update, @model_changes) if !disable_observer && self.integrated_resources.present?
  end

  def publish_to_update_channel
    return unless account.features_included?(:agent_collision)
    agent_name = User.current ? User.current.name : ""
    message = HELPDESK_TICKET_UPDATED_NODE_MSG % {:account_id => self.account_id, 
                                                  :ticket_id => self.id, 
                                                  :agent_name => agent_name, 
                                                  :type => "updated"}
    publish_to_tickets_channel("tickets:#{self.account.id}:#{self.id}", message)
  end

  def set_dueby(sla_detail)
    account = Account.current
    created_time = self.created_at || Time.zone.now
    total_time_worked = ticket_states.resolution_time_by_bhrs.to_i
    previous_due_by = due_by
    self.due_by = get_resolution_due_by(created_time, total_time_worked, sla_detail, business_hour)
    Rails.logger.info "Ticket Sla update - #{id}_#{account.id}, pervious_due_by: #{previous_due_by}, curr_due_by: #{due_by}, time spent: #{total_time_worked}" rescue false if id.present? && Account.current.csk_l2_logs?
    self.frDueBy = get_response_due_by(created_time, total_time_worked, sla_detail, business_hour)
    return if previous_due_by.eql?(due_by)
    @model_changes.update({
      :due_by => [previous_due_by,due_by]
    })
  end

  # v2 - calculate if not overdue
  def over_due_with_sla_v2(sla_limit, total_time_worked)
    sla_dueby_v2? && sla_limit < total_time_worked
  end

  def get_resolution_due_by(created_time, total_time_worked, sla_detail, business_calendar)
    return sla_detail.calculate_due_by(created_time, total_time_worked, business_calendar) if !over_due_with_sla_v2(sla_detail.resolution_time, total_time_worked)
    due_by
  end

  def get_response_due_by(created_time, total_time_worked, sla_detail, business_calendar)
    return sla_detail.calculate_frDue_by(created_time, total_time_worked, business_calendar) if fr_nil_and_not_overdue?(total_time_worked, sla_detail) || fr_set_in_timer_stopped_state_and_not_overdue?

    frDueBy
  end

  def fr_nil_and_not_overdue?(total_time_worked, sla_detail)
    self.ticket_states.first_response_time.nil? && !(over_due_with_sla_v2(sla_detail.response_time, total_time_worked))
  end

  def fr_set_in_timer_stopped_state_and_not_overdue?
    return unless fr_dueby_v2?

    fr_time = self.ticket_states.first_response_time
    !fr_time.nil? && !frDueBy.nil? && status_changed? && off_to_on_or_resolved_status? && frDueBy >= ticket_states.sla_timer_stopped_at && fr_time >= ticket_states.sla_timer_stopped_at
  end

  def fr_dueby_v2?
    Account.current.itsm_fr_dueby_calc_v2?
  end

  def calculate_dueby_and_frdueby?
    changed_to_sla_timer_calculated_status? || changed_from_sla_timer_stopped_status_to_closed_or_resolved?
  end
  alias :off_to_on_or_resolved_status? :calculate_dueby_and_frdueby?

  def changed_to_sla_timer_calculated_status?
    !(ticket_status.stop_sla_timer or ticket_states.sla_timer_stopped_at.nil?)
  end

  def changed_from_sla_timer_stopped_status_to_closed_or_resolved?
    changed_to_closed_or_resolved? && !previous_state_was_resolved_or_closed_state? && previous_state_was_sla_stop_state?
  end

  def changed_to_closed_or_resolved?
    ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(ticket_status.status_id)
  end

  def previous_state_was_resolved_or_closed_state?
    ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(@model_changes[:status][0])
  end

  def previous_state_was_sla_stop_state?
    status_info = account.ticket_status_objects_by_key[@model_changes[:status][0]]
    sla_timer = status_info ? status_info.stop_sla_timer? : false
    sla_timer
  end

  def is_off_to_off_state?
    !changed_to_sla_timer_calculated_status? && previous_state_was_sla_stop_state?
  end

  def regenerate_reports_data
    set_reports_redis_key(account_id,created_at)
    set_reports_redis_key(account_id,ticket_states.resolved_at) if is_resolved_or_closed? && (updated_at.strftime("%Y-%m-%d") != ticket_states.resolved_at.strftime("%Y-%m-%d"))
  end

  def is_resolved_or_closed?
    [::Ticket::TicketField::TicketStatus::RESOLVED,::Ticket::TicketField::TicketStatus::CLOSED].include?(self.status) && self.ticket_states.resolved_at
  end

  def regenerate_data?
    (@model_changes.keys & report_regenerate_fields).any? && (created_at.strftime("%Y-%m-%d") != updated_at.strftime("%Y-%m-%d"))
  end

  FIELDS_TO_REGENERATE = [:source, :ticket_type, :group_id, :priority, :responder_id,TicketConstants::DEPARTMENT_ID_COLUMN]

  def report_regenerate_fields
    regenerate_fields = [:deleted, :spam,:responder_id]
    if account.features?(:report_field_regenerate)
      regenerate_fields.concat(FIELDS_TO_REGENERATE)
      #account.event_flexifields_with_ticket_fields_from_cache.each {|tkt_field| regenerate_fields.push(tkt_field[:flexifield_name].to_sym)}
    end
    regenerate_fields
  end

  def manual_sla?
    self.manual_dueby && self.due_by && self.frDueBy
  end

  def assign_flexifield
    build_flexifield
    build_ticket_additional_data if !ticket_additional_data # Build ticket additional data if not present
    build_non_filterable_data
    build_multi_select_values(multi_dropdown_data: {}) unless multi_select_values
    self.ff_def = FlexifieldDef.find_by(account_id: account_id, name: "Ticket_#{account_id}").id
    assign_ff_values custom_field, self
    @custom_field = @custom_field_via_cache = @custom_field_via_cache_for_api = nil
  end
  
  # def update_group_escalation
  #   if @model_changes.key?(:group_id)
  #     ticket_states.group_escalated = false
  #     ticket_states.save if ticket_states.changed?
  #   end
  # end

  def stop_recording_timestamps
    self.record_timestamps = false
    true
  end

  def start_recording_timestamps
    self.record_timestamps = true
    true
  end

  def common_condition_for_updation?
    field_changed = new_record? || flexifield.changed? || changed_condition? || schema_less_ticket.sla_policy_id_changed?
    return true if field_changed
    DUEBY_CALCULATION_FIELDS.each { |field_name| return true if field_value_changed?(field_name) }
    false
  end

  def resolution_updation_condition?
    Rails.logger.info "Validating conditions to update Resolution time, common_condition_for_updation?: #{common_condition_for_updation?}, status_changed?: #{status_changed?}, is_off_to_off_state?: #{is_off_to_off_state?}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
     common_condition_for_updation? || (status_changed? && !is_off_to_off_state?)
  end

  def condition_for_dueby?
    if Account.current.itsm_new_dueby_condition?
      priority_changed? || schema_less_ticket.sla_policy_id_changed? || schema_less_ticket.business_calendar_id_changed? || (status_changed? && off_to_on_or_resolved_status?)
    else
      common_condition_for_updation? || (status_changed? && calculate_dueby_and_frdueby?)
    end
  end

  def build_reports_hash
    current_action_time = created_at || Time.zone.now
    if responder_id
      schema_less_ticket.set_first_assign_bhrs(current_action_time, ticket_states.first_assigned_at, self.group)
      schema_less_ticket.set_agent_assigned_flag
    end
    schema_less_ticket.set_group_assigned_flag if group_id
    schema_less_ticket.reports_hash = {} unless schema_less_ticket.reports_hash.is_a?(Hash)
    schema_less_ticket.reports_hash["init_time"] = current_action_time.to_fs(:db)
    schema_less_ticket.reports_hash['lifecycle_last_updated_at'] = current_action_time
    schema_less_ticket.reports_hash['ticket_created_by'] = created_by_user_id
    schema_less_ticket.created_by = created_by_user_id
  rescue => e
    HelpdeskReports::Logger.log("build_reports_hash failed inside ticket-callbacks", e)
  end

  def created_by_user_id
    return User.current.id if User.current
    ((@model_changes.key?(:responder_id)) && (@model_changes[:source].try(:last) == TicketConstants::SOURCE_KEYS_BY_TOKEN[:slack])) ? responder_id : requester_id
  end

  def time_zone_now
    @time_zone_now ||= Time.zone.now
  end
  # @FS - reports specific hook
  # This method has to be removed once the latest FD code is pulled-in (as of Sep 2016)
  def update_reports_hash
    reports_hash_changed = false
    if self.schema_less_ticket.requires_reports_hash_init?
      self.schema_less_ticket.init_reports_hash
      reports_hash_changed = true
    end
    if (@model_changes.key?(:responder_id) && responder)
      if @model_changes[:responder_id][0].nil?
        schema_less_ticket.set_first_assign_bhrs(self.created_at, ticket_states.first_assigned_at, self.group)
      else
        schema_less_ticket.update_agent_reassigned_count("create") 
      end
      schema_less_ticket.set_agent_assigned_flag
      reports_hash_changed = true
    end
    
    if (@model_changes.key?(:group_id) && group)
      schema_less_ticket.update_group_reassigned_count("create") if @model_changes[:group_id][0]
      schema_less_ticket.set_group_assigned_flag
      reports_hash_changed = true
    end
    
    if (@model_changes.key?(:status) && reopened_now?)
      schema_less_ticket.set_last_resolved_at(ticket_states.resolved_time_was)
      schema_less_ticket.update_reopened_count("create")
      reports_hash_changed = true
    end

    schema_less_ticket.update_requester_update_count("create") if @model_changes.except(:updated_at).present? && requesters_list.include?(User.current&.id)

    reports_hash_changed = true if update_ticket_lifecycle
    # schema_less_ticket.save if reports_hash_changed
  rescue => e
    HelpdeskReports::Logger.log("update_reports_hash failed inside ticket-callbacks", e)
  end

  def update_ticket_lifecycle
    @ticket_lifecycle = {}
    ticket_group = nil
    return false if (%i[responder_id group_id status] & @model_changes.keys).empty?
    ticket_group = @model_changes.key?(:group_id) ? Group.find_by(id: @model_changes[:group_id][0]) : group

    @ticket_lifecycle = schema_less_ticket.update_lifecycle_changes(time_zone_now, ticket_group, [::Ticket::TicketField::TicketStatus::RESOLVED,::Ticket::TicketField::TicketStatus::CLOSED].include?(status))
    return true
  end

  #Added For Service Request Reports
  def ticket_delete_restore
    if @model_changes.include?(:deleted) #ticket deletion/restoration
      begin
        Thread.current[:event_uuid] = self.event_uuid
         self.requested_catalog_items.each { |item|
          item.manual_publish_to_rmq("update",RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY,{:manual_publish => true, :skip_comparison => true},{:deleted => @model_changes[:deleted]})
         }
      rescue => e
         HelpdeskReports::Logger.log("Service Catalog Reports - Ticket deletion update error", e)
      end
    end 
  end

  def ticket_delete_restore_central
    # ticket deletion/restoration
    requested_catalog_items.each { |item| item.send(:push_to_central_v2) } if @model_changes.include?(:deleted)
  end

  def ticket_agent_reassign
    return if Account.current.deprecated_team_huddle?
    if self.account.collaboration_enabled? && @model_changes.keys.include?(:responder_id) 
      args = {
        :agent_update => true,
        :subject => self.subject,
        :responder_id => self.responder_id,
        :display_id => self.display_id
      }
      SidekiqWorker.enqueue(CollabUpdatesWorker,args)     
    end
  end

  def update_successor_tickets
    ticket = self
    return if ticket.nil? || !(onboarding_ticket? || offboarding_ticket?)
    return if ticket.successor_ticket.blank? || !([::Ticket::TicketField::TicketStatus::RESOLVED, ::Ticket::TicketField::TicketStatus::CLOSED].include?(ticket.status))
    SidekiqWorker.enqueue_at(3.seconds.from_now, Ticket::TicketMappingWorker, { predecessor_ticket_id: ticket.id, acc_id: ticket.account_id })
  end

  def update_schema_less_ticket(raise_exception=true)
    if schema_less_ticket.changed?
      begin
        schema_less_ticket.save!
      rescue => e
        raise ActiveRecord::RecordInvalid.new(self) if raise_exception
        NewRelic::Agent.notice_error(e) 
      end
    end
  end

  def check_lsr_reminder
    if spam? || deleted? || status == ::Ticket::TicketField::TicketStatus::CLOSED
      @loaner_item.deschedule_reminder
    else
      @loaner_item.schedule_reminder
    end
  end

  def lsr_reminder_conditions?
    (@model_changes.key?(:spam) || @model_changes.key?(:deleted) || (@model_changes.key?(:status) && (status == ::Ticket::TicketField::TicketStatus::CLOSED || @model_changes[:status][0] == ::Ticket::TicketField::TicketStatus::CLOSED))) && self.loaner_service_request?  && @loaner_item.delivered?
  end

  def unset_lsr_changes
    self.isescalated = self.fr_escalated = self.manual_dueby = false
    self.escalation_level = nil
  end

  def delete_lsr_req
    if (@model_changes.key?(:spam) || @model_changes.key?(:deleted)) && (spam? || deleted?) && self.loaner_service_request? 
      @loaner_item.cmdb_requests.destroy_all
    end
  end

  def lsr_type_change?
    ticket_type_changed? && TicketConstants.request_ticket_type?(ticket_type_was) && loaner_service_request?
  end
  
  def agent_or_group_changed?
    group_id_changed? || (responder_id_changed? && responder_id.present?)
  end

  def ws_or_agent_or_group_changed?
    agent_or_group_changed? || workspace_id_changed?
  end

  def increment_daily_ticket_count
    SpamWatcher::Analyser.increment_daily_ticket_count(Account.current)
  end

  # 1. If the responder doesn't belong to the group suggested by tfs, don't display the suggested group
  # 2. don't show suggestions for closed & resolved tickets
  def update_show_predicted
    return unless show_ml_tfs?
    
    return self.show_ml_tfs = false if is_resolved_or_closed?

    unless show_group_prediction? 
      if ml_tfs_attributes[:fields].length > 1
        ml_tfs_attributes[:fields].except!("group_id")
      else
        self.show_ml_tfs = false
      end
    end
  end

  def check_agent_or_group_changed_or_ticket_reopen
    (group_id_changed? || responder_id_changed? || reopened_now? || workspace_id_changed?)
  end

  def remove_invalid_responder_id
    return unless group_id && responder_id
    self.responder_id = nil unless group.includes_agent?(responder_id, workspace_id)
  end

  def remove_invalid_responder_id_for_msp
    if group_id.nil?
      self.responder_id = nil unless WorkspaceStrategies::Helpers::User.fetch(:workspace_access, responder, workspace_id)
    else
      self.responder_id = nil unless group.includes_agent?(responder_id, workspace_id)
    end
  end

  def remove_invalid_group_id
    self.group_id = nil if workspace.groups_from_cache.detect { |grp| grp.id == group_id }.blank?
  end

  def unset_business_agent
    return if workspace.business_workspace?
    self.responder_id = nil if responder&.business_agent?
  end

  def check_deactivated_agent?
    return unless reopened_now? && self.responder&.deactivated_agent?
    self.responder_id = nil
  end

  def off_to_on_status
    @off_status ||= Account.current.ticket_statuses.where(stop_sla_timer: 1).pluck(:status_id)
    @model_changes[:status].first.in?(@off_status) && !@model_changes[:status].last.in?(@off_status) if @model_changes.key?(:status) && @model_changes[:status].first.present?
  end

  # Remove due by changes from activity if changed due by is same or less than 1 min since we dont show second in activity
  def hide_dueby_activity?
    @central_changes[:due_by] && (@central_changes[:due_by].first.present? && (@central_changes[:due_by].first - @central_changes[:due_by].last).abs.div(60) < 1)
  end

  def needs_health_update?
    return false if account.itom_shm_default_status? || !account.features_included?(:service_awareness)
    return true if destroyed? || @model_changes[:ticket_type]&.include?('Incident') || @model_changes[:ticket_type]&.include?('Major Incident')

    (incident? || major_incident?) && (@model_changes.keys & [:priority, :status, :deleted, :spam]).any?
  end

  def update_service_health
    if Account.current.itam_powered_from_device42?
      item_ids = cmdb_requests.itam_services.pluck(:item_id)
      SidekiqWorker.enqueue(Itam::BusinessService::ServiceHealthStatusUpdaterWorker, { item_ids: item_ids}) if item_ids.present?
    else
      item_ids = cmdb_impacted_services.pluck(:item_id)
      Asset::ServiceHealthStatusUpdateWorker.enqueue({ item_ids: item_ids}) if item_ids.present?
    end
  end

  def clear_memoized_non_filterable_data
    remove_instance_variable(:@non_filterable_values) if defined?(@non_filterable_values)
  end

  def nullify_associations
    return true unless workspace.business_workspace?
    itil_ticket&.update({problem_id: nil, change_id: nil, change_cause_id: nil})
  end

  def check_ba_restrict?
    (workspace_id_changed? || agent_or_group_changed?) && responder_id.present?
  end

  def reset_mi_custom_fields
    default_ticket_type = account.ticket_fields.find_by(field_type: 'default_ticket_type')
    mi_picklist = account.ticket_types_from_cache.detect { |f| f[:value] == TicketConstants::MAJOR_INCIDENT }
    return unless mi_picklist

    mi_section = default_ticket_type.sections.detect { |s| s.section_picklist_mappings.first.picklist_id == mi_picklist[:id] }
    return unless mi_section

    section_fields = mi_section.section_fields.select { |f| f.base_field.workspace_id == workspace_id }

    # On MI demote, setting all the major incident section field values to nil
    section_fields.each do |sf|
      if sf.base_field.name.start_with?('msf')
        safe_send('multi_select_fields=', { sf.base_field.name => [] })
      elsif sf.base_field.field_type == 'custom_lookup'
        safe_send('lookup_fields=', { sf.base_field.name => [] })
      elsif !%w[custom_content].include?(sf.base_field.field_type)
        safe_send("#{sf.base_field.name}=", nil)
      end
    end

    # Handling for nested_field => dependant_fields. Need special handling for this
    nested_fields = section_fields.select { |sf| sf.base_field.field_type == 'nested_field' }.map(&:base_field).flat_map(&:nested_fields)
    nested_fields.each { |f| safe_send("#{f.name}=", nil) }
  end

  def update_associated_tasks
    columns_modified = @model_changes.try(:keys) & [:group_id, :responder_id, :status, :workspace_id]
    return if columns_modified.blank?
    Task::Service::UpdateAssociatedTaskService.update_parent_entity_columns(self, columns_modified)
    Task::Service::UpdateAssociatedTaskService.update_task_columns(self, columns_modified) if account.msp?
  end

  def ticket_summary_changed?
    Account.current.ticket_summary_enabled? && summary_changed?
  end

  def update_summary_details
    current_time = Time.now.utc.to_s
    if summary.present?
      self.summary_info = summary_info.merge(created_at: current_time) unless summary_info.key?(:created_at)
    else
      summary_info.delete(:created_at)
      ticket_summary_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: account_id, ticket_display_id: display_id }
      BaseRedis.remove_key(ticket_summary_key)
    end
    self.summary_info = summary_info.merge(updated_by: User.current.id, updated_at: current_time, outdated: false)
  end

  def generate_resolution_summary?
    Account.current.ticket_summary_enabled? && Account.current.ticket_resolution_summary? && @model_changes.key?(:status) && changed_to_closed_or_resolved?
  end

  def update_resolution_summary
    SidekiqWorker.enqueue(Ticket::TicketSummaryWorker, { account_id: account_id, ticket_id: id })
  end

  # Updates the workspace ID of the entities associated to the ticket.
  # Add other entities that needs to be updated when ticket's workspace is updated.
  def propagate_workspace_update
    post_incident_report&.update(workspace_id: workspace_id)
  end

  def revoke_sharer_access
    SidekiqWorker.enqueue(Ticket::SharerAccessRevokeWorker, { ticket_id: id })
  end

  def clear_esign_requests
    return unless (@model_changes && @model_changes.include?(:deleted) && @model_changes[:deleted][1]) || status == ::Ticket::TicketField::TicketStatus::CLOSED
    requested_items_ids = requested_catalog_items.collect { |item| item.id if item.esign_document? }.compact
    signature_requests = Account.current.signature_requests.active.awaiting_signature.where(requested_item_id: requested_items_ids)
    return if signature_requests.blank?
    SidekiqWorker.enqueue(ESignature::SignatureDestroyRequester, { sign_request_ids: signature_requests.map(&:sign_request_id), action: :cancel })
  end

  def ticket_type_changed_to_service_incident?
    saved_changes.key?(:ticket_type) && saved_changes.dig(:ticket_type).first.eql?(TicketConstants::INCIDENT) && TicketConstants.request_ticket_type?(ticket_type)
  end

  def process_survey_required?
    account.csat_survey_serv? && relevant_changes.present? && EmailNotification.enabled?(Account.current) && (!respond_to?(:skip_survey_notification) || !skip_survey_notification)
  end

  def relevant_changes
    @relevant_changes ||= begin
      saved_changes.slice(*Csat::Constants::TRACKED_TICKET_ATTRIBUTES).tap do |changes|
        changes.merge!(@model_changes[:flexifield_changes].slice(major_incident_type_col_name)) if major_incident? && major_incident_type_col_name && @model_changes.include?(:flexifield_changes)
      end
    end
  end

  def major_incident_type_col_name
    @major_incident_type_col_name ||= workspace.memoized_all_ticket_fields_by_name["major_incident_type_#{account_id}"]&.prefered_col_name
  end

  def enqueue_survey_matching_process
    SidekiqWorker.enqueue(Csat::SurveyMatchWorker, { entity_id: id, changes: relevant_changes, current_user_id: User.current&.id, workspace_id: workspace_id, account_id: account_id })
  end

  def mark_as_spam
    self.spam = true
  end

  def auto_assign_group_from_email_config_enabled?
    MemoizeUntil.min(:auto_assign_group_from_email_config) do
      BaseRedis.key_exists?(Redis::RedisKeys::AUTO_ASSIGN_GROUP_FROM_EMAIL)
    end
  end
  end
end
