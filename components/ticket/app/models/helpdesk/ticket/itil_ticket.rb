  class Helpdesk::Ticket
  module ItilTicket
    extend ActiveSupport::Concern

  included do
  include FormatDates
  include Itil::ApprovalReminderMethods
  include Itil::ApprovalModelHelper
  include Workspace::NonArchivedScope
  include Workspace::Migration::TicketDataMigrationService
  include ::Itam::CmdbRequestsAssociation
  include Ticket::ItamCommonMethods

  attr_accessor :changed_by_observer, :disable_pagerduty, :catalog_requested_item_added, :catalog_requested_item_removed, :get_exclude_child_incidents

  before_validation :build_associations, on: :create

  before_validation :set_ticket_type

  before_validation :set_priority_matrix, unless: Proc.new { service_request? or zendesk_import? or ams? }

  validates_inclusion_of :urgency, in: ::TicketConstants::URGENCY_TOKEN_BY_KEY.keys, message: "should be a valid urgency" #for api
  validates_inclusion_of :impact, in: ::TicketConstants::IMPACT_TOKEN_BY_KEY.keys, message: "should be a valid impact" #for api

  validate :ticket_type_inclusion

  after_validation :set_requested_for, :set_itil_parameters

  delegate :approval_status,
    :requested_for, :hierarchy, :orphan_ticket?, :major_ticket?, :minor_ticket?, :link_project, 
    :unlink_project, :approval_requested?, :approval_approved?, :approval_rejected?, :approval_peer_responded?, 
    :everyone_type?, to: :itil_ticket, allow_nil: true

  delegate :wf_event_id, :wf_event_id=, :wf_event_id_changed?, to: :schema_less_ticket, allow_nil: true

  delegate :business_calendar_id, :business_calendar_id=,
    to: :schema_less_ticket, allow_nil: true

  delegate :dex_asset_name, :dex_asset_name=,
    to: :schema_less_ticket, allow_nil: true

  delegate :change, to: :itil_ticket, allow_nil: true

  delegate :change_cause, to: :itil_ticket, allow_nil: true

  scope :incidents_for_change, lambda { |id, type, other_type| list_all_incidents_for_change(id, type, other_type) }

  scope :changes_for_incident, lambda { |ticket_id| list_all_changes_for_incident(ticket_id) }

  scope :incidents_for_problem, -> { list_all_incidents_for_problem }

  scope :incidents_for_project, -> { 
    where("project_id is null and ticket_type = 'Incident' and helpdesk_tickets.account_id = itil_tickets.account_id")
    .joins(:itil_ticket)
    .order("updated_at DESC").limit(25)
  }

  scope :overdue_inside, lambda { |start, stop|
    where([" helpdesk_tickets.due_by >= ? and helpdesk_tickets.due_by <= ?", start, stop])
  }

  scope :by_agent , lambda { |agent_id|
    if agent_id.eql?("0")
      where('responder_id IS NULL')
    elsif agent_id.present?
      where(responder_id: agent_id)
    end
  }
  
  scope :by_group, lambda  { |group_id|
    where(group_id: group_id) unless group_id.blank?
  }

  scope :incidents, -> { where(ticket_type: ::TicketConstants::INCIDENT) }
  scope :incidents_and_major_incidents, -> { where(ticket_type: [::TicketConstants::INCIDENT, ::TicketConstants::MAJOR_INCIDENT]) }
  scope :service_requests, -> { where(ticket_type: ::TicketConstants::SERVICE_REQUEST) }
  scope :non_onboarding, -> { where.not(source: ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]) }

  scope :latest, -> { 
    where(deleted: false).order("updated_at DESC").limit(25)
  }
  has_many :impacted_itam_services, -> { where(requestable_type: 'Helpdesk::Ticket').impacted_itam_services }, class_name: 'Itam::Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy

  before_update :parent_deleted_or_spam, if: :service_request? #before_update and not validate bcoz restore is done through update_attribute which will not call validations

  after_update :cancel_approvals, if: :cancel_requested_approvals?

  after_commit :on_ticket_type_change, on: :update, unless: :via_ws_migration_tool?

  after_commit :act_on_status_change, on: :update

  after_commit :act_onboarding_requester_change, on: :update, if: :onboarding_requester_changed?
  after_update :act_offboarding_requester_change, if: :offboarding_requester_changed?

  after_commit :on_ticket_delete_or_spammed, on: :update, if: :delete_or_spam_changed?

  after_commit :set_task_as_completed, on: :update, if: :is_closed_or_deleted?

  after_commit :push_update_to_integration, on: :update, if: :can_be_pushed_to_integration?

  after_commit :update_successor_tickets, on: :update

  after_commit :bulk_cancel_requested_approvals, on: :update, if: -> { ::Account.current.itsm_cancel_approvals? && cancel_requested_approvals? }

  after_commit -> { 
    update_reminder_schedule(reminder_needed?(self,true),
      ::Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:ticket]) 
  }, on: :update, if: :service_request_and_spam_changed?

  attr_accessor :service_requested_for #added for service catalog
  end
  SLA_CALCULATION_FIELDS = %w(group_id source ticket_type department_id category sub_category item_category ticket_type impact urgency subject responder_id multi_select ticket_additional_data workspace_id)

  def human_display_id
    return "#{::TicketConstants::TICKET_TYPES_PREFIX_MAPPING[ticket_type]}-#{display_id}" if ::TicketConstants::TICKET_TYPES_PREFIX_MAPPING.key?(ticket_type)
    display_id
  end

  def service_request?
    ::TicketConstants.request_ticket_type?(ticket_type)
  end

  class_methods do
    def list_all_changes_for_incident(ticket_id)
      Account.current.itil_changes.joins(:secondary_module_mappings).where('itil_module_mappings.primary_item_id in (?)', ticket_id).exclude_archived_ws
    end

    def list_all_incidents_for_change(id, type, other_type)
      where_cond = type.eql?('change') ? {} : {ticket_type: ::TicketConstants::INCIDENT}
      where_cond[:workspace_id] = ::Workspace.non_business_ws_ids
      Account.current.tickets.where.not(id: Account.current.itil_module_mappings.where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: [::Itil::ModuleMapping::MODULES_CLASS_MAP[:change], ::Itil::ModuleMapping::MODULES_CLASS_MAP[:change_cause]], secondary_item_id: id).distinct.pluck(:primary_item_id)).where(where_cond).order('updated_at DESC').limit(25)
    end

    def list_all_incidents_for_problem
      where_cond = {ticket_type: ::TicketConstants::INCIDENT}
      where_cond[:workspace_id] = ::Workspace.non_business_ws_ids
      ::Account.current.tickets.where.not(id: ::Account.current.itil_module_mappings.where(primary_item_type: ::Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: [::Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]]).distinct.pluck(:primary_item_id)).where(where_cond).order('updated_at DESC').limit(25)
    end
  end

  def incident?
    ticket_type == ::TicketConstants::INCIDENT
  end

  def major_incident?
    ticket_type == ::TicketConstants::MAJOR_INCIDENT
  end

  def alert?
    ticket_type == ::TicketConstants::ALERT
  end

  def related_tickets_count
    minor_ticket? ? 1 : minor_tickets.size
  end

  def closed_child_tickets_count
    minor_tickets.exclude_archived_ws.resolved_and_closed_tickets.count
  end

  def active_child_tickets_count
    minor_tickets.exclude_archived_ws.count
  end

  def requested_catalog_categories
    return unless service_request?
    self.catalog_items.select("category_id")
  end

  def requested_parent_catalog_item
    return unless service_request?
    requested_parent_item.item_id if requested_parent_item
  end

  def requested_parent_catalog_category
    return unless service_request?
    requested_parent_item.item.category_id if requested_parent_item
  end

  def service_request_cost
    return 0.0 unless self.service_request?
    catalog_items.sum("catalog_requested_items.quantity*catalog_items.cost").to_f
  end

  # rubocop:disable Naming/PredicateName
  def has_requested_items_with_visible_cost?
    catalog_items.where(cost_visibility: true).exists?
  end
  # rubocop:disable Naming/PredicateName

  def service_request_visible_cost
    return unless service_request?
    catalog_items.where(cost_visibility: true).sum("catalog_items.cost*catalog_requested_items.quantity").to_f
  end

  def service_request_visible_cost_with_currency
     "#{::Account.current&.currency_symbol}#{'%.2f' % service_request_visible_cost}"
  end

  def add_approvers_to_cc(member_emails)
    self.cc_email = self.class.default_cc_hash if self.cc_email.blank?
    prev_size = self.cc_email[:approvers_emails].size rescue 0 # nil check
    member_emails = member_emails + self.cc_email[:approvers_emails] rescue member_emails # nil check
    member_emails.uniq!
    if prev_size < member_emails.size
      self.cc_email_will_change!
      self.cc_email.merge!(approvers_emails: member_emails)
    end
  end

  def owner
    responder
  end

  def workflow_owner
    ::Va::Config::TICKET_WORKFLOW
  end

  def cmdb_requests_attributes=(req_attr)
    service_type = req_attr['cmdb_request_type']&.eql?('service')
    # Change needed while onboarding Impacted Service to Analytics
    store_associate_ci_count unless service_type
    asset_added = req_attr[:assets]
    item_ids = asset_added.map(&:id) if asset_added
    item_ids ||= req_attr["item_ids"].is_a?(Array) ? req_attr["item_ids"] : req_attr["item_ids"].split(",").uniq.reject { |a| a.blank? }.map(&:to_i)

    unless self.new_record?
      existing_requests = fetch_existing_requests(service_type)
      associated_item_ids = existing_requests.map(&:item_id)
      existing_requests.each { |cmdb_request| item_ids.exclude?(cmdb_request.item_id) && cmdb_request.destroy } if req_attr[:delete_existing_assets]# destroy assets other than current ones
    end
    item_ids = item_ids - (associated_item_ids || [])
    item_ids.each do |req_id|
      req_attributes = { item_id: req_id }.tap do |hash|
        hash[:added_by] = req_attr['added_by'] if req_attr['added_by']
      end
      service_type ? cmdb_impacted_services.build(req_attributes) : cmdb_requests.build(req_attributes)
    end
    unless item_ids.empty?
      @model_changes ||= {}
      if asset_added.present?
        asset_added = asset_added.select { |asset| item_ids.include?(asset.id) } # select only the asset requests built now
      else
        asset_added = account.config_items.where(id: item_ids).select([:display_id, :name, :impact])
      end
      added_array = asset_added.each_with_object([]) { |asset, arr| arr << { id: asset.display_id, name: asset.name } }      
      if !self.service_request? && \
      account.features_included?(:priority_matrix) && workspace.auto_ticket_impact_switch_enabled? && !service_type
        self.reassign_impact(asset_added.map(&:impact).max)
      end
      @model_changes.update({ asset_association_key(req_attr['cmdb_request_type']) => { added: added_array }})
    end
  end

  def device42_cmdb_requests_attributes=(req_attr)
    Rails.logger.info("message=associating CIs for ticket, account_id=#{::Account.current.id}, ticket_id=#{id}, req_attr=#{req_attr.inspect}")
    request_builder = ::Itam::Cmdb::RequestsBuilder.new(req_attr, cmdb_requests)
    new_requests = request_builder.collect_new_requests
    filtered_requests = request_builder.remove_duplicates(new_requests) # Remove duplicates db - new
    items_hash = filtered_requests.each_with_object(Hash.new { |h, k| h[k] = [] }) do |item, hash|
      hash[item[:item_type]] << item[:item_id]
    end
    filtered_requests.each { |attrs| cmdb_requests.build(attrs) }
    return unless can_reassign_impact?(req_attr)
    reassign_impact(ci_max_impact(items_hash))
  end

  [:category, :sub_category, :item_category].each do |element|
    define_method("#{element}=") do |val|
      val = val.blank? ? nil : RailsFullSanitizer.sanitize(val.to_s)
      write_attribute(element, val) 
    end
  end

  def location
   self.requester.location 
  end

  def department_name
    self.department.try(:name)
  end

  # assoc_change, assoc_change_cause
  # assoc_change_id, assoc_change_cause_id
  # assoc_changes, assoc_change_causes
  # assoc_changes_ids, assoc_change_causes_ids
  [:change, :change_cause].each do |element|
    define_method("assoc_#{element}") do
      # changes_attribute_for_getter, change_causes_attribute_for_getter
      safe_send("#{element.to_s.pluralize}_attribute_for_getter", attribute_type: :subject, skip_multiple: true)
    end

    define_method("assoc_#{element}_id") do
     # changes_attribute_for_getter, change_causes_attribute_for_getter
     safe_send("#{element.to_s.pluralize}_attribute_for_getter", attribute_type: :display_id, skip_multiple: true)
    end

    define_method("assoc_#{element.to_s.pluralize}") do
      # changes_attribute_for_getter, change_causes_attribute_for_getter
      safe_send("#{element.to_s.pluralize}_attribute_for_getter", attribute_type: :subject)
    end

    define_method("assoc_#{element.to_s.pluralize}_ids") do
      # changes_attribute_for_getter, change_causes_attribute_for_getter
      safe_send("#{element.to_s.pluralize}_attribute_for_getter", attribute_type: :display_id)
     end
  end

  def assoc_problem
    problems_attribute_for_getter(attribute_type: :subject)
  end

  def assoc_problem_id
    problems_attribute_for_getter(attribute_type: :display_id)
  end

  def list_changes(skip_multiple: false)
    if !skip_multiple
      itil_changes.exclude_archived_ws
    else
      itil_changes.exclude_archived_ws.first
    end
  end

  def list_change_causes(skip_multiple: false)
    # change from_non_archived_ws to exclude_archived_ws for CollectionProxy
    if !skip_multiple
      itil_change_causes.exclude_archived_ws
    else
      itil_change_causes.exclude_archived_ws.first
    end
  end

  def list_problems
    # only one problem can be linked per ticket
    itil_problems.exclude_archived_ws.first
  end

  def list_projects
    itil_ticket.project
  end

  def list_journey_requests
    journey_request_ids = journey_requests_mapping.pluck(:secondary_item_id)
    journey_request_ids.map { |id| ::Journey.new(id: id) }
  end

  def journey_requests_attribute_for_getter(attribute_type: :id)
    results = list_journey_requests
    results.try(:map) { |obj| obj.send(attribute_type) } || results.try(attribute_type)
  end

  def changes_attribute_for_getter(attribute_type: :id, skip_multiple: false)
    results = list_changes(skip_multiple: skip_multiple)
    results.try(:map) { |obj| obj.send(attribute_type) } || results.try(attribute_type)
  end

  def change_causes_attribute_for_getter(attribute_type: :id, skip_multiple: false)
    results = list_change_causes(skip_multiple: skip_multiple)
    results.try(:map) { |obj| obj.send(attribute_type) } || results.try(attribute_type)
  end

  def problems_attribute_for_getter(attribute_type: :id)
    list_problems.try(attribute_type)
  end

  def associated_asset_ids
    config_items.ids
  end

  def associated_assets
    if loaner_service_request?
      requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).first.config_items.exclude_archived_ws.as_json(only: [:display_id, :name], root: false, tailored_json: true)
    else
        config_items.exclude_archived_ws.as_json(only: [:display_id, :name], root: false, tailored_json: true)
    end
  end

  def assoc_asset_id
    if loaner_service_request?
      self.requested_catalog_items.first.config_items.first.try(:display_id)
    else
      self.config_items.first.try(:display_id)
    end
  end

  def requestable_entity
    loaner_service_request? ? requested_catalog_items.first : self
  end

  def associated_cis_and_services_ids
    requestable_entity.cmdb_requests.select(:item_id, :item_type).group_by(&:item_type_name).transform_values { |v| v.map(&:item_id) }
  end

  def is_closed_or_deleted?
    (self.status == ::Ticket::TicketField::TicketStatus::CLOSED) or self.deleted
  end
  
  def department_head
    self.department.head if self.department
  end

  def owner_name
    owner.try(:name)
  end
  ::TicketConstants::URGENCY_IMPACT.each do |ticket_field|
    define_method("#{ticket_field}_name") do
      ::TicketConstants.send("translate_#{ticket_field}_name", self.send("#{ticket_field}"))
    end
  end

  def related_ticket_ids
    major_ticket? ? (minor_tickets.exclude_archived_ws.ids + minor_archived_tickets.exclude_archived_ws.ids).insert(0, id) : [id]
  end

  def set_approval_status(status = ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested], approval)
    ActiveRecord::Base.transaction do
      itil_ticket.update(approval_status: status, status_approval: approval)
      nullify_wf_event_id if status == ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
    end
  end

  def has_approvals?
    approvals.active_approvals.present?
  end

  def approval_requested_or_approved?
    Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] == self.approval_status || ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] == self.approval_status
  end

  def actual_requester
    self.requested_for_user || self.requester
  end

  def ams?
    self.source == ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
  end

  def update_sla_values esc_field,esc_value,esc_level=nil
    old_esc_value = self.send("#{esc_field}")
    self.send("#{esc_field}=",esc_value)
    send('updated_at=', self.class.send(:current_time_from_proper_timezone))
    self.class.where(id: id).update_all(esc_field.to_sym => esc_value, updated_at: updated_at)
    # manual trigger for reports
    self.trigger_central_changes_v2({"#{esc_field}": [old_esc_value, esc_value]})
    self.manual_publish_to_rmq("update", ::RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, 
      {:model_changes => { :"#{esc_field}" => [old_esc_value, esc_value] }, :ingest_timestamp => Time.now.to_f})
    self.schema_less_ticket.update_attribute(:escalation_level, esc_level) if esc_level 
  end

  def create_initial_activity
    unless spam?
      #conditions splitted in order to avoid frequent queries fired for "requested_for" & "requested_for_user"
      if ::User.current && ::User.current.id != requester_id && self.source != ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:feedback_widget]
        activity_data = {'eval_args' => {'responder_path' => ['responder_path',{'id' => requester.id, 'name' => requester.name }]}} 
        long_descr = 'activities.tickets.logged_user_ticket.long'
        short_descr = 'activities.tickets.logged_user_ticket.short'
      elsif ::User.current && self.source != ::TicketConstants::SOURCE_KEYS_BY_TOKEN[:feedback_widget] && requested_for && User.current.id != requested_for 
        activity_data = {'eval_args' => {'responder_path' => ['responder_path',{'id' => requested_for_user.try(:id), 
                                                              'name' => requested_for_user.try(:name) }]}}
      else
        activity_user = requester
      end
      create_activity(activity_user || ::User.current, long_descr || 'activities.tickets.new_ticket.long', activity_data || {},
        short_descr || 'activities.tickets.new_ticket.short')
    end
  end

  def create_department_activity
    msp_enabled = account.features_included?(:msp_plugin)
    long_desc, short_desc = msp_enabled ? ["long_msp", "short_msp"] : ["long", "short"]
    create_activity(User.current, "activities.tickets.department_updated.#{long_desc}", 
        {'name' => self.department ? self.department.name : "none" }, "activities.tickets.department_updated.#{short_desc}")
  end

  def create_category_activity
    return if category.blank?
    create_activity(User.current, 'activities.tickets.category_change.long',
          {'category_name' => category}, 'activities.tickets.category_change.short')
  end

  def create_sub_category_activity
    return if sub_category.blank?
    create_activity(User.current, 'activities.tickets.sub_category_change.long',
          {'sub_category_name' => sub_category}, 'activities.tickets.sub_category_change.short')
  end

  def create_item_category_activity
    return if item_category.blank?
    create_activity(User.current, 'activities.tickets.item_category_change.long',
          {'item_category_name' => item_category}, 'activities.tickets.item_category_change.short')
  end

  def requesters_list
    req_list = [self.requester_id]
    if service_request?
      req_list << self.requested_for unless self.requested_for == self.requester_id
    end
    req_list
  end

  #Methods for mobile requester login starts here
  def conversation_for_requester(page = nil, no_of_records = 5, includes=[])
    public_notes.visible.exclude_source('meta').newest_first.includes(includes).paginate(page: page, per_page: no_of_records)
  end

  def conversation_since_for_requester(since_id)
    return public_notes.visible.exclude_source('meta').newest_first.since(since_id)
  end

  def conversation_before_for_requester(before_id)
    return public_notes.visible.exclude_source('meta').newest_first.before(before_id)
  end

  def conversation_count_for_requester(page = nil, no_of_records = 5)
    public_notes.visible.exclude_source('meta').size
  end

  # overridden from ticket callbacks to check for department change on ticket
  def changed_condition?
    return true if flexifield.changed? || non_filterable_data&.model_changes.present? || catalog_requested_item_added
    SLA_CALCULATION_FIELDS.each { |field_name| return true if field_value_changed?(field_name) }
    false
  end

  ::TicketConstants::URGENCY_IMPACT.each do |ticket_field|
    define_method("create_#{ticket_field}_activity") do
      create_activity(User.current, "activities.tickets.#{ticket_field}_change.long",
         {"#{ticket_field}_name" => send("#{ticket_field}_name")}, "activities.tickets.#{ticket_field}_change.short")
    end
  end

  #Methods for mobile requester login ends here

  def build_requested_catalog_items(requested_item, values, is_parent = true)
    return unless (is_parent || values[:selected])
    requested_item_value_attributes = values.delete(:requested_item_value_attributes)
    values = valid_fields_with_condition(requested_item, values)
    additional = requested_catalog_items.build(permit_hash(values))
    values[:item] ? (additional.item = values[:item]) : (additional.item_id = values[:item_id])
    additional.item_type = requested_item.item_type
    additional.requested_item_value_attributes = requested_item_value_attributes
    additional.is_parent = is_parent
    additional
  end

  def valid_fields_with_condition(requested_item, values)
    return values unless requested_item.loaned? && !Current.private_api?

    with_extracted_keys(values, :from_date, :to_date) do |filtered_values|
      valid_fields_hash(filtered_values)
    end
  end

  def with_extracted_keys(hash, *keys)
    extracted = hash.slice(*keys)
    remaining = hash.except(*keys)
    result = yield(remaining)
    result.merge(extracted)
  end

  def permit_hash(hash = {})
    permitted_hash = hash.except(*ApiRequestedItemsHelper::ATTACHMENT_PARAMS)
    ActionController::Parameters.new(permitted_hash).permit!
  end

  def watcher?(user)#never used as on May 13, 2019
    subscriptions.find_by(user_id: user.id)
  end

  def remove_related_tickets  #destroying major-minor association
    #when parent and child are deleted as part of bulk destroy, the hierarchy is preloaded, in order to avoid "undefined method destroy for nil", try has been added
    (self.minor_ticket? ? self.major_tickets_association&.destroy : self.minor_tickets_association.each{|assoc| assoc&.destroy}) unless self.orphan_ticket?
  end
  
  def reassign_impact(highest_asset_impact)
    if highest_asset_impact.to_i > self.impact.to_i
      Rails.logger.info "Helpdesk::Ticket#reassign_impact - account:#{account.id} - updating ticket impact from:#{self.impact} to:#{highest_asset_impact}"
      self.impact = highest_asset_impact
    end
  end

   #table ui printer methods
  def field_selected? options,field
   options[:select_fields].include? field
  end

  def all_attachments
    ticket_attachments = attachments + cloud_files
    return ticket_attachments unless Account.current.itsm_sr_item_attachment?
    return ticket_attachments unless service_request?
    all_requested_item_attachments = requested_item_attachments + requested_item_cloud_files
    ticket_attachments + all_requested_item_attachments
  end

  def attachment_list(options)
    [].tap do |attachment_list|
      attachment_list.concat(attachments) if options[:attachments]
      attachment_list.concat(cloud_files) if options[:cloud_files]
      attachment_list.concat(requested_item_attachments) if options[:item_attachments]
      attachment_list.concat(requested_item_cloud_files) if options[:item_cloud_files]
    end
  end

  def alert_count
    # add ams feature and ams source checks if this is reused
    ::Ams::TicketService.new(incident_id: display_id).alert_count
  end

  def requested_parent_item
    @requested_parent_item ||= requested_catalog_items.detect { |req_item| req_item.is_parent }
  end

  def predecessor_ticket
     successor_tickets_mappings.first.predecessor_ticket if successor_tickets_mappings.present?
  end

  def predecessor_archived_ticket
    predecessor_ticket_id = successor_tickets_mappings&.first&.predecessor_ticket_id
    Account.current.archived_tickets.find_by(ticket_id: predecessor_ticket_id) if predecessor_ticket_id.present?
  end

  def successor_tickets
    return successor_ticket
  end

  def predecessor_ticket_id
    predecessor_ticket_id = successor_tickets_mappings&.first&.predecessor_ticket_id
    Account.current.tickets.find(predecessor_ticket_id).display_id if predecessor_ticket_id.present?
  end

  def successor_ticket_ids
    successor_ticket_ids = predecessor_tickets_mappings&.map(&:successor_ticket_id)
    successor_ticket_ids.present? ? Account.current.tickets.find(successor_ticket_ids).map(&:display_id) : []
  end

  def problems_count
    list_problems.nil? ? 0 : 1
  end

  private

  def set_requested_for
    if self.new_record?
      self.service_requested_for ||= self.requester
      self.itil_ticket.requested_for = self.service_requested_for.id
    # requested_for can be nil for older tickets
    elsif (self.requested_for.nil? && self.service_requested_for.nil?) || (!self.service_request? && self.requester_id_changed?)
      self.itil_ticket.requested_for = self.requester.id
      self.itil_ticket.save!
    elsif self.service_requested_for # && !self.new_record?
      self.itil_ticket.requested_for = self.service_requested_for.id
      self.itil_ticket.save! if self.itil_ticket.requested_for_changed?
    end
  end

  def build_associations
    self.itil_ticket || build_itil_ticket
  end

  def set_itil_parameters
    # handled in set_requested_for
    # user = self.itil_ticket.set_requested_for unless user
    if self.department_id_changed? && !self.department_id.nil? && self.department.nil?
      self.department_id = self.department_id_was #allow only the departments that are present(api case).
    else
      self.department_id ||= requested_for_user.department_users.first.try(:department_id)
    end 
  end

  def set_ticket_type
    should_set_request_type = (
        !workspace.incident_enabled? ||
        (workspace.incident_enabled? && ::TicketConstants.request_ticket_type?(ticket_type))
      )

    if should_set_request_type
      self.ticket_type = workspace.request_ticket_type.value
    else
      self.ticket_type ||= 'Incident'.freeze
    end
  end

  def on_ticket_type_change
    return unless @model_changes.include?(:ticket_type) && @model_changes[:ticket_type]
    if ::TicketConstants.request_ticket_type?(@model_changes[:ticket_type][0]) && !::TicketConstants.request_ticket_type?(@model_changes[:ticket_type][1]) # Conversion from SR to any ticket type
      bulk_cancel_requested_approvals
      requested_catalog_items.destroy_all
      # Retain parent child associations for SR # delete child tickets and their major ticket association # Remove parent child association if child SR is converted to Incident
    elsif !::TicketConstants.request_ticket_type?(@model_changes[:ticket_type][0]) && ::TicketConstants.request_ticket_type?(self.ticket_type) # Conversion from any ticket type to SR (includes INC -> Alert , INC -> SR, Alert -> SR) # Retain parent child associations for INC
      cmdb_requests.joins("join cmdb_config_items on cmdb_requests.item_id = cmdb_config_items.id and cmdb_requests.account_id = cmdb_config_items.account_id").where("cmdb_config_items.usage_type = #{::Catalog::ItemConstants::ITEM_TYPE[:loaner]}").destroy_all
    end
  end

  def on_ticket_delete_or_spammed
    self.cmdb_requests.destroy_all
    service_request? ? delete_or_spam_children : remove_related_tickets
  end

  def closed_or_resolved_or_deleted?
    saved_change_to_status? && !active? || (saved_change_to_deleted? && deleted?)
  end

  def set_task_as_completed
    return if RequestStore.store[:ticket_bulk_closure]
    # Revisit this area for individual ticket close
    self.itil_tasks.non_completed_tasks.each do |task|
      ::Task::TaskActionService.call(item: task, task_params: {status: ::Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}, parent_obj: self, action: :update, skip_validation: true)
    end
  end

  def cancel_approvals
    return if Account.current.approvals_writes_to_service? || RequestStore.store[:ticket_bulk_closure]
    self.approvals.requested_approvals.each { |approval| approval.cancel!}
  end

  def push_update_to_integration
    if @model_changes.present? && !@model_changes[:updated_at] #Check to prevent unnecessary worker enqueuing(:updated_at attribute will be set as part of note creation also)
      SidekiqWorker.enqueue(::Integrations::PagerdutyWorker,{:event => "trigger_updates", :act_on_id => self.id, :act_on_class => self.class.name, :model_changes => @model_changes})
    end
  end

  def ticket_type_inclusion
    type_check = workspace.ticket_types_from_cache.map(&:value).include?(self.ticket_type)

    return if type_check
    return if ticket_type == 'Alert'.freeze && account.has_alert_ticket_type?
    mi_base_condition = major_incident? && account.features_included?(:major_incident)
    # Allow major incident updates when feature is there or when an account is in retention period
    return if restored_now? ? mi_base_condition : (mi_base_condition || BaseRedis.sorted_key_exists(::Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, account.id))
    errors.add(:ticket_type, I18n.t("activerecord.errors.messages.inclusion"))
    throw(:abort)
  end

  def set_priority_matrix
    self.urgency ||= ::TicketConstants::URGENCY_KEYS_BY_TOKEN[:low]
    self.impact ||= ::TicketConstants::IMPACT_KEYS_BY_TOKEN[:low]
    return unless conditions_priority_matrix
    enabled_priority_matrix = ::WorkspaceStrategies::Helpers::PriorityMatrix.fetch('priority_matrix', workspace)
    self.priority = enabled_priority_matrix.priority_values["#{self.urgency}_#{self.impact}"] || ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low] if enabled_priority_matrix
  end

  def conditions_priority_matrix
    account.features_included?(:priority_matrix) && (new_record? || urgency_changed? || impact_changed?)
  end

  def act_on_status_change
    return if @model_changes.exclude?(:status)
    if status == ::Ticket::TicketField::TicketStatus::CLOSED && major_ticket?
      enqueue_child_action(:close)
    elsif reopened_now? && minor_ticket?
      major_ticket.update({status: ::Ticket::TicketField::TicketStatus::OPEN}) if major_ticket.status == ::Ticket::TicketField::TicketStatus::CLOSED && major_ticket.service_request?
    end
  end

  def act_onboarding_requester_change
    onboarding_request.requester_id = requester_id
    onboarding_request.save!
  end

  def act_offboarding_requester_change
    offboarding_request.requester_id = requester_id
    offboarding_request.save!
  end

  def delete_or_spam_children
    return major_tickets_association&.destroy if minor_ticket?
    action = self.deleted ? :deleted : (self.spam ? :spam : nil)
    enqueue_child_action(action) if action
  end

  def enqueue_child_action(action)
    SidekiqWorker.enqueue(::Itil::ParentChild::PerformActionOnChildTickets, { account_id: account_id, parent_id: display_id, action: action, get_exclude_child_incidents: get_exclude_child_incidents })
  end

  def parent_deleted_or_spam
    if ((deleted_changed? && !deleted?) || spam_changed? && !spam?) && minor_ticket?
      if (major_ticket.deleted? || major_ticket.spam?)
        errors.add(:base, I18n.t('itil.related_tickets.child_tickets_restore'))
        throw(:abort)
      end
    end
  end

  def delete_or_spam_changed?
    (@model_changes.include?(:deleted) && self.deleted?) || (is_spam_changed? && self.spam?)
  end

  def onboarding_requester_changed?
    @model_changes.include?(:requester_id) && onboarding_request.present?
  end

  def offboarding_requester_changed?
    @model_changes.include?(:requester_id) && offboarding_request.present?
  end

  def is_spam_changed?
    @model_changes.include?(:spam)
  end

  def service_request_and_spam_changed?
    service_request? && is_spam_changed?
  end

  def can_be_pushed_to_integration?
    !disable_pagerduty and Account.current.installed_app_data(:pagerduty)
  end

  def field_value_changed?(field_name)
    safe_send("#{field_name}_changed?")
  end

  def nullify_wf_event_id
    return if wf_event_id.nil? && workflow_event&.additional_config&.dig(:type) != ::Helpdesk::Initializers::WfBase::SPECIAL_NODE_TYPES_BY_VALUE['approval']
    schema_less_ticket.update_column(::Helpdesk::SchemaLessTicket.wf_event_id, nil) # using update column for nullify wf_event_id to avoid ticket callbacks
  end

  def fetch_existing_requests(service = false)
    service ? cmdb_impacted_services : cmdb_requests
  end

  def asset_association_key(association_type)
    case association_type
    when 'service'
      'services'
    else
      'assets'
    end
  end

  def store_associate_ci_count
    RequestStore.store[::TicketConstants::ASSOCIATE_CI_TO_TICKET] = true
  end

  def bulk_cancel_requested_approvals
    return if RequestStore.store[:ticket_bulk_closure]
    ::Approval::ApprovalActionService.call(parent_obj: self, action: :cancel_requested_approvals)
  end

  def cancel_requested_approvals?
    service_request? && closed_or_resolved_or_deleted?
  end

  def can_reassign_impact?(req_attr)
    !service_request? && account.features_included?(:priority_matrix) && workspace.auto_ticket_impact_switch_enabled? # TODO: should add condition to avoid reassigning impact when request is from Services tab
  end
  end
end
