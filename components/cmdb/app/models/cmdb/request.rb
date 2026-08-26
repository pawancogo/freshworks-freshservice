class Cmdb::Request < ApplicationRecord

  include ::UtilityConcerns::CentralService
  include Va::Observer::CommonWorkflowUtil
  include Va::Observer::Util
  include Va::Observer::ItilObserverUtil
  include Itil::SaveModelChanges
  include Workspace::NonArchivedScope

	self.table_name = "cmdb_requests"
  self.primary_key = :id

  attr_accessor :impact_analysis, :system_operation

  concerned_with :central_v2_methods
  include ::Cmdb::Request::CentralV2Methods
	belongs_to_account
	belongs_to :requestable, polymorphic: true
  belongs_to :item, class_name: 'Cmdb::ConfigItem'
  belongs_to :requested_item, class_name: "Catalog::RequestedItem", :foreign_key => :bigint_cr_01

  default_scope -> { where(item_type: ITEM_TYPE[:cmdb_config_item]) }
  scope :impacted_service_requests, -> { where(item_type: ITEM_TYPE[:cmdb_service]) }
  scope :impacted_assets, -> { where(item_type: [ITEM_TYPE[:cmdb_config_item], ITEM_TYPE[:cmdb_service]]) }
  scope :archived_impacted_service_requests, -> { impacted_service_requests.where(requestable_type: Archival::ArchivalConstants::POLYMORPIC_TICKET_MODEL_TYPE) }
  scope :impacted_service_analyzer_requests, -> { where(added_by: ADDED_BY[:impacted_service_analyser]) }
  scope :non_impacted_service_analyzer_requests, -> { where.not(added_by: ADDED_BY[:impacted_service_analyser]) }
  after_commit ->(obj) { obj.publish_report_updates('create') }, on: :create
  after_commit ->(obj) { obj.publish_report_updates('destroy') }, on: :destroy

  after_commit :publish_auto_refresh_updates, on: [:create, :destroy]

  central_publishable on: [:create,:destroy]
  after_commit :trigger_create_observer, on: :create
  after_commit :service_health_update, on: [:create, :destroy], if: :needs_health_update?
  after_commit :trigger_impact_analysis, on: [:create, :destroy], if: :analyse_impacts?

  after_commit :update_requestable_es_index, :push_ticket_pir_to_central, on: [:create, :destroy]

  ITEM_TYPE = {
    cmdb_config_item: 1,
    cmdb_application: 2,
    cmdb_service: 3
  }.freeze

  # workflow/any other automated addition can be added later.
  # Not using :user anywhere now. just to make sure '0' refers non-system addition
  ADDED_BY = {
    user: 0,
    impacted_service_analyser: 1,
    alert_management: 2
  }.freeze

  ITEM_TYPE.each do |type, type_code|
    define_method("#{type}_type?") do
      item_type == type_code
    end
  end

  ADDED_BY.each do |actor, actor_code|
    define_method("added_by_#{actor}?") do
      added_by == actor_code
    end
  end

  include FsRabbitMq::Publisher

  REPORT_REQUESTABLE_TYPES = ["Catalog::RequestedItem", "Itil::Problem", "Helpdesk::Ticket", "Itil::Change", "Itil::Release"]
  ITIL_REQUESTABLE_TYPES = %w(Itil::Problem Itil::Change Itil::Release)
  DUMMY_MODEL_CHANGES = {:associated_ci_count=>[0,1], :skip_comparison => true}
  CMDB_DUMMY_MODEL_CHANGES = {:associated_changes_count=>[0,1], :skip_comparison => true}

  class << self

    def quantity_field
      :integer_cr_01
    end

    def requested_item_id_field
      :bigint_cr_01
    end
  end

  def quantity
    self.integer_cr_01
  end

  def requested_item_id
    self.bigint_cr_01
  end

	def publish_report_updates(action)
    return unless REPORT_REQUESTABLE_TYPES.include?requestable_type
    # Setting this only for data_validation purpose
    Thread.current[:event_uuid] = self.event_uuid
    case requestable_type
    when "Itil::Problem"
      self.account.problems.find(requestable_id).publish_to_rabbitmq("problem","update", DUMMY_MODEL_CHANGES)
    when "Itil::Change"
      self.account.itil_changes.find(requestable_id).publish_to_rabbitmq("change","update", DUMMY_MODEL_CHANGES)
    when "Itil::Release"
      self.account.releases.find(requestable_id).publish_to_rabbitmq("release","update", DUMMY_MODEL_CHANGES)
    when "Helpdesk::Ticket"
      update_ticket_report_props(requestable, action, false) unless ITEM_TYPE[:cmdb_service].eql?(item_type)
    when "Catalog::RequestedItem"
      ticket = self.account.tickets.find(requestable.service_request_id)
      update_ticket_report_props(ticket, action, true)
    end
    self.account.config_items.find(item_id).publish_to_rabbitmq("cmdb","update", CMDB_DUMMY_MODEL_CHANGES)
  rescue ActiveRecord::RecordNotFound
  rescue => e
     HelpdeskReports::Logger.log("Reports CI Types Publish Error", e)
     NewRelic::Agent.notice_error(e,{:custom_params => {:description => "CI Types Publish error - Reports" }})
  end

  def publish_auto_refresh_updates
    return unless requestable_type.eql?("Helpdesk::Ticket") && requestable
    requestable.manual_ar_publish("update".freeze, {:manual_publish => true, :assoc_update => true })
    rescue => e
      Rails.logger.info("Asset-Ticket association AutoRefresh Publish error")
  end

    def to_mob_json      
      as_json(
          :only => [:id, :created_at, :updated_at],
          :include => {
            :item => {
              only: [ :id, :display_id, :name],
              :methods => [:business_impact],
              :include => {
                :user => {
                  :only => [:name, :id]                  
                }
              }
            }
          },
          :root => false
        )
    end

  def fulfilled_request?
    requested_item_id.present?
  end

  def software?
    item_type == ITEM_TYPE[:cmdb_application]
  end

  def added_by_impacted_service_analyser?
    added_by == ADDED_BY[:impacted_service_analyser]
  end
		 
	private

  def current_user_id
      User.current.try(:id)
  end

  def trigger_create_observer
    return unless @model_changes || user_present?
    changed_key = (item_type == ITEM_TYPE[:cmdb_service]) ? :impacted_service_added : :associated_asset_added
    @model_changes.merge!({ changed_key => @model_changes[:item_id][1] })
    if requestable_type.eql?('Helpdesk::Ticket')
      enqueue_workflow_job
    elsif ITIL_REQUESTABLE_TYPES.include?(requestable_type)
      enqueue_itil_workflow_job
    end
  end

  def update_ticket_report_props(ticket, action, is_catalog_requested_item)
    return unless ticket && ticket.schema_less_ticket
    ticket.schema_less_ticket.send("update_associated_ci_count", action)
    ticket.schema_less_ticket.save
    ticket.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true, :skip_comparison => true})
    ticket.trigger_central_changes_v2 if action.eql?('destroy') && (is_catalog_requested_item || software?)
  rescue => e
    HelpdeskReports::Logger.log("Ticket Reports - Asset count update err", e)
  end

  def association_action
    @association_action ||=  (transaction_include_any_action?([:destroy]) ? :removed : :added)
  end

  def needs_health_update?
    requestable_type.eql?("Helpdesk::Ticket") && item_type.eql?(ITEM_TYPE[:cmdb_service]) && (requestable&.incident? || requestable&.major_incident?) && item&.service_aware?
  end

  def service_health_update
    Asset::ServiceHealthStatusUpdateWorker.enqueue({ item_id: item_id, event_info: worker_event_initiator_additional_info})
  end

  def update_requestable_es_index
    requestable.update_es_index(true) if (requestable_type == 'Helpdesk::Ticket'.freeze) || (requestable_type == 'Itil::Change'.freeze) || (requestable_type == 'Itil::Release'.freeze)
  end

  def push_ticket_pir_to_central
    requestable.post_incident_report.send(:push_to_central_v2) if cmdb_service_type? && requestable_type.eql?('Helpdesk::Ticket') && requestable.post_incident_report
  end

  # added here since assets can be removed through config item association (not Change => cmdb_requests_attributes)
  def trigger_impact_analysis
    case requestable_type
    when 'Itil::Change'
      # in change - we already have a logic of associate, dissociate and refresh and that cannot be achieved through Cmdb::Requests::ImpactedServiceAnalyzer now because of limits and param structure.
      SidekiqWorker.enqueue(Change::ImpactedServiceAnalyser, { id: requestable_id, assets_removed: [item_id]  })
    when 'Helpdesk::Ticket'
      worker_event_info = worker_event_initiator_additional_info[:alert_info] || {}
      SidekiqWorker.enqueue(Cmdb::Requests::ImpactedServiceAnalyzer, { requestable_id: requestable_id, requestable_type: requestable_type, item_id: item_id, transaction_type: (persisted? ? :create : :destroy ), alert_event_info: worker_event_info  })
    end
  end

  # impact_analysis is added only in the cmdb/items_controller detach_item_from_module
  def analyse_impacts?
   (ticket_impact_analysis? || change_impact_analysis?)
  end

  def ticket_impact_analysis?
    account.features_included?(:service_awareness) &&
    'Helpdesk::Ticket'.freeze.eql?(requestable_type) &&
    (cmdb_config_item_type? || cmdb_service_type?) &&
    (added_by_user? || added_by_alert_management?) &&
    (requestable.major_incident? || requestable.incident?)
  end

  def change_impact_analysis?
    "Itil::Change".freeze.eql?(requestable_type) &&
      impact_analysis && cmdb_config_item_type? && destroyed?
  end

  def worker_event_initiator_additional_info
    return unless 'Helpdesk::Ticket'.freeze.eql?(requestable_type)
    {}.tap do |event_info|
      alert_info = RequestStore.read('health_status_event_info')
      event_info[:alert_info] = alert_info if alert_info.present? && (added_by_impacted_service_analyser? || added_by_alert_management?)
      event_info[:ticket_info] = {
        id: requestable.id,
        action: central_v2_operation
      }
    end
  end
end
