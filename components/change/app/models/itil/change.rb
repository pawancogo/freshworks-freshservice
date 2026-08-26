class Itil::Change < ApplicationRecord
  include Itil::ChangeConstants
  include Va::ItilDispatcherUtil
  include Itil::TaskChangeIntegrationMethods
  include Itil::ApprovalActions
  include ProjectMethods
  include Mobile::Actions::Change
  include Itil::ApprovalModelMethods
  include Itil::Pcr
  include Marketplace::DataApiConcern
  include Itil::ApprovalModelHelper
  include StateMachine::Enabler
  include Itil::StateTransitionUtils
  include Enrichment::Constant
  include Itil::ApiCommonMethods
  include Freshrelease::FreshreleaseUtil
  include Itil::MultiselectMethods
  include Itil::LookupMethods
  include Change::MatchingWindowsHelper
  include Itil::ConstructLocations
  include PlanningConcern
  include Workload::StatusCategoryConcern
  include Workspace::NonArchivedScope
  include Portal::WorkspaceScope
  include Sla::Public::SlaForEntity
  include ::InstanceManagementConcerns::FairUsagePolicy
  include ApiSlaSummaryMethods
  include UseIndex

  STATUS_FIELD = "status"
  STATEFLOW_ID_COLUMN = "state_flow_id"
  MIN_PLANNED_YEAR_ALLOWED = 1991

  #include RabbitMq::Change

  self.table_name = "itil_changes"

  self.primary_key = :id

  serialize :cc_email, Hash

  require_dependency "itil/custom_reports/common/change_rabbitmq_properties"

  include ::Itil::CustomReports::Common::ChangeRabbitmqProperties

  attr_accessor :changed_by_observer, :status_approval, :project, :skip_lifecycle_validation, :workflow_approval_info, :approval_meta_info, :skip_workflow_execution, :risk_policy_application_context, :risk_calculated_by_policy_computation
  attr_writer :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time

  xss_sanitize only: [:subject], plain_sanitizer: [:subject]

  # Model associations
  belongs_to :release, class_name: 'Itil::Release'
  belongs_to :life_cycle, class_name: 'StateMachine::StateFlow', foreign_key: :state_flow_id
  belongs_to :change_window, class_name: 'Itil::ChangeWindow', foreign_key: :change_window_id

  has_one :backout_plan , class_name: 'Itil::BackoutPlan', dependent: :destroy
  has_one :change_impact , class_name: 'Itil::ChangeImpact', dependent: :destroy
  has_one :change_plan , class_name: 'Itil::ChangePlan', dependent: :destroy
  has_one :change_reason , class_name: 'Itil::ChangeReason', dependent: :destroy
  has_one :change_review , class_name: 'Itil::ChangeReview', dependent: :destroy
  has_one :change_state , class_name: 'Itil::ChangeState', dependent: :destroy
  has_one :custom_field , class_name: 'Itil::ChangeCustField', dependent: :destroy, inverse_of: :change
  has_many :cab_agenda , class_name: 'Itil::CabAgenda', dependent: :destroy
  has_one :schema_less_data, class_name: 'Change::SchemaLessData', foreign_key: :itil_id, dependent: :destroy

  has_many :change_analysis_plans, class_name: "Itil::ChangeAnalysisPlan", dependent: :destroy
  has_many :itil_tickets, class_name: 'Itil::Ticket'
  has_many :itil_ticket_caused , class_name:  'Itil::Ticket' , foreign_key: "change_cause_id"

  has_many :secondary_module_mappings, -> { where(secondary_item_type: [Itil::ModuleMapping::MODULES_CLASS_MAP[:change], Itil::ModuleMapping::MODULES_CLASS_MAP[:change_cause]]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id

  has_many :tickets_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :tickets, class_name: 'Helpdesk::Ticket', through: :tickets_mapping, source: :primary_requestable, source_type: 'Helpdesk::Ticket'

  has_many :tickets_caused_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change_cause]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :tickets_caused, class_name: 'Helpdesk::Ticket', through: :tickets_caused_mapping, source: :primary_requestable, source_type: 'Helpdesk::Ticket'

  has_many :problems_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: :primary_item_id, dependent: :destroy
  has_many :itil_problems, class_name: 'Itil::Problem', through: :problems_mapping, source: :secondary_requestable, source_type: 'Itil::Problem'

  has_many :incidents, -> { where("helpdesk_tickets.account_id = itil_tickets.account_id") }, 
    through: :itil_tickets, foreign_key: "change_id", source: :ticket
  has_many :incidents_caused, -> { where("helpdesk_tickets.account_id = itil_tickets.account_id") }, 
    through: :itil_ticket_caused, source: :ticket

  has_many :archived_tickets_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:archived_ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change]) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :archived_tickets_mapping, source: :primary_requestable, source_type: 'Helpdesk::ArchivedDB::Ticket'

  has_many :archived_tickets_caused_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:archived_ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change_cause]) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :archived_tickets_caused, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :archived_tickets_caused_mapping, source: :primary_requestable, source_type: 'Helpdesk::ArchivedDB::Ticket'

  has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy, inverse_of: :itil_changes
  has_many :problems, class_name: 'Itil::Problem'

  has_many :watchers, class_name: 'Itil::Watcher', as: :watchable, dependent: :destroy

  # Used for APIs
  belongs_to :requester_only_fetch_name, -> { select([:id, :name, :email, :last_name, :delta, :deleted, :mobile, :phone, :job_title, :freshid_user_id, :location_id, :vip_user, :helpdesk_agent]) },
    class_name: 'User', foreign_key: :requester_id
  belongs_to :responder_fetch_selected_only, -> { select([:id, :name, :email, :last_name, :deleted, :mobile, :phone, :delta]).where('users.helpdesk_agent = true') },
    class_name: 'User', foreign_key: :owner_id

  # Impacted Services through Cmdb::Request
  has_many :cmdb_impacted_service_requests, -> { impacted_service_requests }, class_name: 'Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy
  # Impacted business services & application groups, from the new Device42 request model
  has_many :services, -> { where(requestable_type: 'Itil::Change').services }, class_name: 'Itam::Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy
  has_many :impacted_itam_services, -> { where(requestable_type: 'Itil::Change').impacted_itam_services }, class_name: 'Itam::Cmdb::Request', foreign_key: 'requestable_id', as: :requestable, dependent: :destroy
  has_many :config_service_items, -> { active }, class_name: "Cmdb::ConfigItem", through: :cmdb_impacted_service_requests, source: :item

  # Non-archived WS config service items associations
  has_many :config_service_items_from_non_archived_ws, -> { active.exclude_archived_ws }, class_name: "Cmdb::ConfigItem", through: :cmdb_impacted_service_requests, source: :item

  has_description_body table_name: 'itil_change_bodies'

  has_one :multi_select_values, class_name: "Itil::ChangeMsValue", inverse_of: :change, dependent: :destroy
  accepts_nested_attributes_for :multi_select_values

  delegate :closed_at, :planning_at, :assigned_at, :approval_at, :pending_release_at, :pending_review_at,
           :resolution_time_by_bhrs, :resolution_time_by_bhrs=, :resolution_time_updated_at=, :sla_timer_stopped_at, :approval_status_updated_at, to: :change_state, allow_nil: true
  delegate :assign_customfield_values, :custom_field_names_hash, :custom_field_attribute,
    to: :custom_field, allow_nil: true

  belongs_to :change_status, -> { where(custom_field_type: "Itil::ChangeField") }, 
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"

  has_many :integrated_resources, class_name: 'Integrations::IntegratedResource', as: 'local_integratable', 
    dependent: :destroy

  # Search related associations
  belongs_to :itil_module_status, -> { where(custom_field_type: "Itil::ChangeField") },
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"
  has_one :itil_module_state , class_name: 'Itil::ChangeState'

  has_one :additional_data, class_name: "Itil::ChangeAdditionalData", dependent: :destroy, inverse_of: :change
  accepts_nested_attributes_for :additional_data

  has_one :task_dependency, -> { where(taskable_type: 'Itil::Change') }, class_name: 'Itil::ItTaskDependency',
    foreign_key: 'taskable_id', as: :taskable, dependent: :destroy
  delegate :tasks_dependency_type, to: :task_dependency, allow_nil: true

  belongs_to :sla_policy, class_name: 'Helpdesk::SlaPolicy'
  belongs_to :business_calendar

  #validations
  validate :validate_workspace
  validate :date_validation
  validate :validate_locked_fields, :on => :update
  validate :validate_change_type
  validates_presence_of :requester_id, message: "should be a valid email address"
  validates_inclusion_of :priority, in: PRIORITY_TOKEN_BY_KEY.keys, message: "should be a valid priority" 
  validates_inclusion_of :impact, in: IMPACT_NAMES_BY_KEY.keys, message: "should be a valid impact"
  validates_inclusion_of :risk, in: RISK_TOKEN_BY_KEY.keys, message: "should be a valid risk"

  # Callbacks
  before_save :set_current_tenant
  before_validation :populate_requester, :set_default_values, :form_dates
  before_create :set_change_state #, :set_approval_status
  # before_update :change_approval_status, :if => :approval_type_changed?
  before_update :check_deactivated_agent?
  after_update :cancel_approvals, if: -> { cancel_requested_approvals? || approval_status_updated_by_workflow? }
  after_update :detach_incidents, :detach_problems, :destroy_associated_ci, :detach_cab_meetings, if: :deleted
  after_commit :reload_change, on: :create
  after_commit :pass_thro_biz_rules, on: :create, unless: :import_id  
  after_commit :update_change_state, on: :update
  after_commit :detach_incidents, :detach_problems, on: :destroy, unless: :deleted
  after_commit :publish_report_updates, on: :update
  after_commit -> { update_approvals_statuses(latest_approvals) }, unless: Proc.new { Account.current.approvals_writes_to_service? }
  after_save :project_activity, if: :saved_change_to_project_id?
  after_commit :process_approval, on: :update
  before_save :update_state_traversal, if: Proc.new { status_changed? && ( state_flow_id.present? || transaction_include_any_action?([:create]) )  }
  before_save :update_change_window, if: :change_window_id_changed?
  after_save :reset_state_traversal
  after_save :store_saved_changes, if: Proc.new { Account.current.approvals_writes_to_service? && approval_status_updated_by_workflow? }
  after_commit :create_calendar_event, on: :create, :if => :agent_assigned?
  after_commit :update_calendar_event, on: :update, :unless => :deleted
  after_commit :delete_calendar_event, on: :update, :if => :deleted
  after_commit :trigger_impacted_analysis, on: [:create, :update], if: :analyse_impacts?
  after_commit :bulk_cancel_requested_approvals, on: :update, if: -> { Account.current.itsm_cancel_approvals? && cancel_requested_approvals? }
  after_commit :enqueue_risk_assessment, on: [:create, :update], unless: :deleted, if: -> { Account.current.itsm_change_risk_mgmt? }

  skip_callback :validate, :trigger_state_change, if: Proc.new { skip_lifecycle_validation }
  skip_callback :validate, :validate_locked_fields, :if => Proc.new { skip_lifecycle_validation }
  # As of now lifecyle is dependent only on change type. If change type is not changed, no need to reset state flow
  # This has to revisited during change fields are added as criteria to lifecycle
  skip_callback :update, :reset_state_flow, if: Proc.new { !change_type_changed? }
  handle_sla_operations service_class: Change::ServiceObjects::SlaService

  # Named scopes
  scope :changes_for_incident, lambda { |change_display_id, account_id|
     where(change_display_id.blank? ? nil : ["account_id = ? and display_id NOT IN (?)", account_id, change_display_id])
    .order("updated_at DESC").limit(25)
  }
  
  # Added this scope to maintain consistancy while searching in link_modules_controller
  scope :changes_for_problems, -> { where() }
  scope :changes_for_release, -> { where(release_id: nil).order("updated_at DESC").limit(25) }
  scope :changes_for_project, -> { where(project_id: nil).order("updated_at DESC").limit(25) }
  scope :active, -> { where(["status != ?","#{CLOSED}"]) }
  scope :exclude, lambda { |ids|
    return if ids.blank?
    where("itil_changes.id not in (?)", ids)
  }
  
  scope :overdue_inside, lambda { |start, stop|
    where("(DATEDIFF(itil_changes.planned_start_date,?) * DATEDIFF(?,itil_changes.planned_end_date)) >= 0", stop, start)
  }
  
  scope :by_group , lambda  { |group_id|
    where(group_id: group_id) unless (group_id.blank? || group_id == CommonConstants::CALENDAR_ALL_GROUPS)
  }

  scope :by_agent , lambda { |agent_id|
    if agent_id.eql?("0")
      where(owner_id: nil)
    elsif agent_id.present?
      where(owner_id: agent_id)
    end
  }
  scope :unresolved, -> { where(["status not in (?)",Itil::ChangeConstants::RESOLVED_STATUSES]) }
  scope :resolved, -> { where(["status in (?)", Itil::ChangeConstants::RESOLVED_STATUSES]) }
  
  #nested_attributes
  accepts_nested_attributes_for :custom_field, :backout_plan, :change_impact, :change_plan, :change_reason, :change_analysis_plans

  REPORTS_DUMMY_MODEL_CHANGES = {:associated_changes_count=>[0,1], :skip_comparison => true}

  COUNT_INDEXED_FIELDS = [:additional_data_changes, :workspace_id, :account_id, :created_at, :deleted, :department_id, :group_id, :owner_id, :requester_id, :status, :approval_status, :impact, :risk,
               :priority, :change_type, :planned_start_date, :planned_end_date]
  COUNT_INDEXED_METHODS = [:watcher_ids]
  COL_NAME_TO_HUMAN_READ_MAP = {
    owner_id: :agent_id }

  private_constant :COL_NAME_TO_HUMAN_READ_MAP
  #including rest of the associations and callbacks here
  include ::Itil::CommonMethods
  include ItilWebhook::WebhookCentralConcern
  central_publishable central_target: :change, blueprint: Change::ChangeBlueprint
  webhook_publishable blueprint: ::Change::ChangeBlueprint, view: :public_api_show, on: [:create, :update]

  after_commit :automator_triggered_approval_status_update, on: :update, if: Proc.new { Account.current.approvals_writes_to_service? }
  
  # Callbacks will be executed in the order in which they have been included.
  # Included rabbitmq callbacks at the last

  include FsRabbitMq::Publisher
  include ::Itil::Activities
  include ::SearchConcerns::EsIndex
  include ::Itil::Notification
  include Itil::TaskUpdatesForOlaConcern

  class << self
    def find_by_param(token, account)
      find_by(display_id: token, account_id: account.id)
    end

    def find_all_by_param(tokens)
      where(display_id: tokens)
    end

    def default_cc_hash
      { :cc_emails => [], :fwd_emails => [] }
    end

    def as_blueprint(options = {})
      default_options = { root: :changes }
      Change::ChangeBlueprint.render_as_json(where(nil), default_options.merge(options))
    end
  end

  def description_text
    Nokogiri::HTML(change_body.description).text
  end

  def as_blueprint(view: :change_approval, options: {})
    Change::ChangeBlueprint.render_as_json(self, view: view, options: options)
  end

  def department_name
    self.department.try(:name)
  end
  alias_method :company_name, :department_name

  # used for tracking system changes in activities
  # translation needed?
  def responder_name
    responder.nil? ? I18n.t('admin.skills.index.no_agent_label') : responder.name
  end

  def build_planning_details(field_id)
    change_analysis_plans.build({field_id: field_id})
  end

  def custom_field_attributes=(attributes)
    build_cust_field
    if attributes.respond_to?(:to_unsafe_h)
      attributes = attributes.to_unsafe_h.with_indifferent_access
    end
    assign_customfield_values(attributes, self)
  end

  def change_field_values=(value_hash)
    value_hash.each do |key, value|
      begin
        field = workspace.memoized_all_change_fields_by_name[key.to_s]
        if field.is_a?(Itil::ChangeField) && field.all_multi_select_field?
          self.multi_select_fields = { key => value }
        elsif field && (!field.is_default_field? && ((field.is_a?(Itil::ChangeField) && field.lookup_field?) || field.global_field?))
          custom_field.set_additional_data(field, value)
        else
          safe_send("#{key}=", value)
        end
      rescue
        Rails.logger.info "Change field is misisng"
      end
    end
  end

  def cmdb_requests_attributes=(req_attr)
    if req_attr['type'].to_i == Cmdb::Request::ITEM_TYPE[:cmdb_service]
      build_impacted_services(req_attr)
    else
      super
    end
  end

  def device42_cmdb_requests_attributes=(req_attr)
    added_by_impact_analyser?(req_attr) ? build_itam_impacted_services(req_attr) : super
  end

  def added_by_impact_analyser?(req_attr)
    Itam::Cmdb::Request::ITEM_TYPE[:business_services].eql?(req_attr[:type].to_i) && Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser].eql?(req_attr[:added_by])
  end

  def build_itam_impacted_services(req_attr)
    Rails.logger.info("method=build_itam_impacted_services, account_id=#{Account.current.id}, change_id=#{id}, req_attr=#{req_attr.inspect}")
    request_builder = Itam::Cmdb::RequestsBuilder.new(req_attr, device42_cmdb_requests)
    new_requests = request_builder.collect_new_requests # Build new requests
    Itam::Cmdb::RequestsDestroyer.new(impacted_itam_services, new_requests).destroy_stale_requests if req_attr[:delete_stale_impacts] # Remove stale impacts
    filtered_requests = request_builder.remove_duplicates(new_requests)
    filtered_requests = handle_breached_impacts(filtered_requests) # Trims impacts if exceeding the respective limit
    filtered_requests.each { |req| services.build(item_id: req[:item_id], added_by: (req[:added_by] || Cmdb::Request::ADDED_BY[:user])) }
  end

  def build_impacted_services(req_attr)
    item_ids = req_attr['item_ids'].split(",").uniq.reject(&:blank?).map(&:to_i)
    associated_item_ids = cmdb_impacted_service_requests.map(&:item_id)
    destroy_cmdb_requests(item_ids, :_impacted_service) if req_attr['delete_existing_services']
    item_ids_added = item_ids - (associated_item_ids || [])
    item_ids_added.each { |req_id| cmdb_impacted_service_requests.build(item_id: req_id, added_by: (req_attr['added_by'] || Cmdb::Request::ADDED_BY[:user])) }
    create_services_model_changes(item_ids_added) if item_ids_added.present?
  end

  def create_services_model_changes(item_ids_added)
    added_array = account.config_items.where(id: item_ids_added).select([:display_id, :name]).map do |service|
      { display_id: service.display_id, name: service.name }
    end
    @services_associated = { services: { added: added_array } }
  end

  def impacted_service_ids
    config_service_items.exclude_archived_ws.ids
  end

  def impacted_d42_business_service_ids
    device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser]).pluck(:item_id)
  end

  def field_value(field_name, fetch_type = nil)
    if field_name.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']) || field_name.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup'])
      all_custom_field_values(field_name, fetch_type)
    else
      safe_send(field_name)
    end
  end

  def all_custom_field_values(field_name, fetch_type)
    values = custom_field_values
    values.merge!(multi_select_data(fetch_type))
    values.merge!(lookup_field_data(fetch_type))
    values[field_name]
  end

  def freshness
    owner ? :reply : :new
  end

  def planning_fields_for_api
    [change_reason, change_impact, change_plan, backout_plan].concat(change_analysis_plans)
  end

  def activity_data_hash
    @data_hash ||= begin
      data_hash_value = generate_activity_hash

      data_hash_value[:release_id].merge!(log_for: release || account.releases.find_by(id: model_changes[:release_id][0])) if model_changes.key?(:release_id)

      data_hash_value.each do |key,value|
        if value[:log_for]
          value[:activity_data].merge!(itil_comment_path_hash(value[:log_for].class.name, value[:log_for].display_id, 'change', display_id))
          value[:self_log_hash][:activity_data].merge!(itil_comment_path_hash('change', display_id, value[:log_for].class.name, value[:log_for].display_id)) if value.key?(:self_log_hash)
        end
      end
      data_hash_value
    end
  end

  def mail_notification
    {
      :module_created => {:notification_type => Itil::EmailNotification::CHANGE_CREATED},
      :agent_assigned => {:notification_type => Itil::EmailNotification::CHANGE_ASSIGNED_TO_AGENT},
      :module_closed => {:notify_agent => Itil::EmailNotification::CHANGE_CLOSED,
              :notify_requester => Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_CHANGE_CLOSED,
              :notify_associated_agent => Itil::EmailNotification::NOTIFY_PROBLEM_AGENT_WHEN_CHANGE_CLOSED,
              :notify_associated_requester => Itil::EmailNotification::NOTIFY_PROBLEM_REQUESTER_WHEN_CHANGE_CLOSED
              },
      :notify_watchers => {:linked_notification => Itil::EmailNotification::NEW_CHANGE_ASSOCIATED_TO_RELEASE,
                          :detached_notification => Itil::EmailNotification::CHANGE_DETACHED_FROM_RELEASE
                        }
    }
  end

  def priority_key
    PRIORITY_TOKEN_BY_KEY[priority]
  end

  def change_type_name
    Itil::ChangeTypeUtils.change_type_name(change_type)
  end

  %w(backout_plan change_reason change_impact change_plan).each do |item|
    define_method("#{item}_description") do
      self.send("#{item}").send(:try, :description)
    end
  end
  
  def approval_status_name
    Itil::Approval.translate_status_by_key(self.approval_status)
  end

  def workflow_owner
    Va::Config::CHANGE_WORKFLOW
  end

  def reopened_now?
    open? && [CLOSED,
                PLANNING,
                APPROVAL,
                PENDING_RELEASE,
                PENDING_REVIEW
                ].include?(model_changes[:status][0])
  end

  def back_to_planning?
    planning? && [CLOSED,
                APPROVAL,
                PENDING_RELEASE,
                PENDING_REVIEW
                ].include?(model_changes[:status][0])
  end

  def back_to_approval?
    awaiting_approval? && [CLOSED,
                PENDING_RELEASE,
                PENDING_REVIEW
                ].include?(model_changes[:status][0])
  end

  def back_to_pending_release?
    pending_release? && [CLOSED,
                PENDING_REVIEW
                ].include?(model_changes[:status][0])
  end

  def back_to_pending_review?
    pending_review? && [CLOSED].include?(model_changes[:status][0])
  end

  def open?
   status == OPEN
  end
  
  def planning?
   status == PLANNING
  end
  
  def awaiting_approval?
   status == APPROVAL
  end
  
  def pending_release?
   status == PENDING_RELEASE
  end
  
  def pending_review?
   status == PENDING_REVIEW
  end

  def closed?
    status == CLOSED
  end
  alias :is_closed :closed?
  alias :completed? :closed?

  def human_display_id
    "CHN-#{display_id}"
  end

  def to_s
    begin
    "#{subject} (##{human_display_id})"
    rescue ActiveRecord::MissingAttributeError
      "#{id}"
    end
  end
  
  def conversation(page = nil, no_of_records = 5, includes=[])
    notes.visible.newest_first.includes(includes).paginate(page: page, per_page: no_of_records)
  end

  def public_notes(includes=[:attachments, :cloud_files, :user])
    notes.public_note.includes(includes)
  end

  def change_conversations(change, page = nil, no_of_records = 5)
    note_scoper(change).visible.newest_first.paginate(page: page, per_page: no_of_records)
  end

  def portal_host
    (self.department && self.department.portal_url) ? self.department.portal_url : account.host
  end

  def to_liquid
    @itil_change_drop ||= Change::ChangeDrop.new self
  end

  def methods_for_as_json
    [:status_name, :impact_name, :priority_name, :requester_name, :owner_name, :group_name, :risk_type, :change_type_name, :approval_status_name, :description, :assoc_release_id,  :associated_assets]
  end
  
  def to_esv2_json
    parameters = {
              root: false,
              tailored_json: true,
              only: [:workspace_id, :account_id, :subject, :display_id, :owner_id, :group_id, :requester_id, :deleted, :release_id, :created_at, :updated_at, :department_id, :project_id, :status, :approval_status, :impact, :risk, :priority, :change_type, :change_window_id],
              methods: [ :human_display_id, :backout_plan_description, :change_impact_description, :change_plan_description, :change_reason_description, :description, :requester_details, :watcher_ids ]
            }
    parameters[:only] << :category << :sub_category << :item_category if account.features_included?(:default_category)
    if additional_data.present?
      parameters[:methods] << :custom_global_dropdowns_tags << :custom_global_dropdowns_values << :custom_global_paragraphs << :custom_global_boolean_tags
    end
    as_json(parameters, false).merge(attachments: es_v2_attachments, custom_multi_select_dropdown_tags: ms_and_lookup_hash[:ms_ids], custom_multi_select_dropdowns: ms_and_lookup_hash[:ms_values], custom_lookup_tags: ms_and_lookup_hash[:lookup_ids], custom_lookup_values: ms_and_lookup_hash[:lookup_values]).merge(field_attributes).to_json
  end

  def es_v2_attachments
    attachments.map(&:content_file_name)
  end

  %w(release project).each do |mod|
    define_method("link_#{mod}") do |arg|
      self.send("#{mod}_id=", arg)
      self.save
    end

    define_method("unlink_#{mod}") do |arg=nil|
      self.send("#{mod}_id=", nil)
      self.save
    end
  end

  def list_incidents
    tickets.exclude_archived_ws
  end

  def list_incidents_caused
    tickets_caused.exclude_archived_ws
  end

  def list_all_incidents
    tickets.exclude_archived_ws.or(tickets_caused.exclude_archived_ws)
  end

  def list_problems
    itil_problems.exclude_archived_ws
  end

  def incidents_attribute_for_getter(attribute_type: :id)
    list_incidents.map(&attribute_type)
  end

  def incidents_caused_attribute_for_getter(attribute_type: :id)
    list_incidents_caused.map(&attribute_type)
  end

  def problems_attribute_for_getter(attribute_type: :id)
    list_problems.map(&attribute_type)
  end

  def method_missing(method, *args, &block)
    begin
      super
    rescue NoMethodError => e
      if field_id = check_planning_section(method)
        return handle_planning_section(method, args, field_id)
      end
      return custom_field_attribute(method, args, self) if custom_field_names_hash.include?(method.to_s.chomp("=").chomp("?"))
      raise e
    end
  end

  def check_planning_section(method)
    name_attr = method.to_s.chomp("=")
    workspace.change_planning_fields_from_cache.detect { |f| f.name.eql?(name_attr) }&.id
  end

  def handle_planning_section(method, args, field_id)
    data = args.first
    plan = change_analysis_plans.detect{|f| f&.field_id.eql?(field_id)}
    if method.to_s.end_with?"="
      if plan.present?
        plan.assign_attributes(description_html: data[:description_html])
      else
        plan = change_analysis_plans.build({field_id: field_id, description_html: data[:description_html]})
      end
      plan.user_id = User.current.try(:id)
      plan
    else
      plan
    end
  end

  def respond_to?(attribute, include_private_methods = false)
    super(attribute, include_private_methods) || check_planning_section(attribute).present?
  end

  # when require_custom_field_as_db_name is absent or sent as false the return data will look like below
  # {:change_plan=>nil, :backout_plan=>"<div>backout val</div>\n", :change_impact=>nil, :change_reason=>nil, :cfp_peer_review=>"<div>some val</div>\n"}
  # when require_custom_field_as_db_name is sent as true the return data will look like below
  # {:change_plan=>nil, :backout_plan=>"<div>backout val</div>\n", :change_impact=>nil, :change_reason=>nil, "cfp_peer_review_1"=>"<div>some val</div>\n"}
  def planning_data(require_custom_field_as_db_name = false)
    planing_details = { change_plan: change_plan&.description_html,
                        backout_plan: backout_plan&.description_html,
                        change_impact: change_impact&.description_html,
                        change_reason: change_reason&.description_html
                       }
    plan_hash = {}.tap { |h| workspace.change_planning_fields_from_cache.each { |f| h[f.id] = f.name unless f.is_default_field? } }
    change_analysis_plans.each do |plan|
      field_name = plan_hash[plan.field_id]
      field_name = field_name[0..field_name.rindex('_') - 1].to_sym unless require_custom_field_as_db_name
      planing_details[field_name] = plan.description_html
    end
    planing_details
  end

    def to_xml(options = {})
     options[:indent] ||= 2
      xml = options[:builder] ||= Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => options[:include],:except => [:account_id, :priority, 
        :status, :impact, :risk, :change_type, :approval_status], :methods => xml_export_methods) do |xml|
        xml.custom_field do
          Workspace.current.change_fields.visible.custom_fields.includes(:nested_fields).each do |field|
            begin
              value = field_value(field.field_name, :value_as_str)
              xml.tag!(field.name.gsub(/[^0-9A-Za-z_]/, ''), value) unless value.blank?

              if field.field_type == "nested_field"
                field.nested_fields.visible.each do |nested_field|
                  nested_field_value = send(nested_field.name)
                  xml.tag!(nested_field.name.gsub(/[^0-9A-Za-z_]/, ''), nested_field_value) unless nested_field_value.blank?
                end
              end
           
            rescue
            end 
          end
        end
      end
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

  # Export Related Methods Begin

  def impact_name
    Itil::ChangeConstants.impact_name(impact)
  end

  def priority_name(unescape_html = false)
    unescape_html ? CGI.unescapeHTML(Itil::ChangeConstants.priority_name(priority)) : Itil::ChangeConstants.priority_name(priority)
  end

  def change_window_name
    self.change_window&.name
  end

  def change_window_meta
    {id:self.change_window&.id, name: self.change_window&.name}
  end 

  def assoc_release
    release&.from_non_archived_ws.try(:subject)
  end

  def assoc_release_id
    release&.from_non_archived_ws.try(:display_id)
  end

  def risk_type
    Itil::ChangeConstants.risk_name(risk)
  end

  # Export Related Methods End

  def set_approval_status(status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested],approval)
    ActiveRecord::Base.transaction do
      set_approval_status_updated_at if update(approval_status: status, status_approval: approval)
      update_es_on_update if Thread.current[:is_workflow_triggered_approval] && @model_changes[:approval_status].present?
      nullify_wf_event_id if status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
    end
  end

  def set_approval_status_updated_at
    change_state.approval_status_updated_at = Time.zone.now # When two objects are created in a transaction, changes made in first object only will be captured in after_commit callbacks(https://guides.rubyonrails.org/active_record_callbacks.html#after-commit-and-after-rollback). If approval is created from workflow via send approval mail to action, approval object is captured in change object which is created in workflow action code. But while setting approval status, new change object is created in set_approvable_status callback method in approval model and changes are captured in new change object. Due to which changes are not captured in ater_commit change model callback methods.
    change_state.save
  end

  def active?
    !self.closed?
  end

  def resolution_time_bhrs
    hhmm(self.resolution_time_by_bhrs)
  end

  def view_privilege_key
    :view_changes
  end

  def edit_privilege_key
    :edit_changes
  end

  # called from view to expose data to marketplace apps
  def dom_helper_data
    {
        :change => self,
        :requester => requester,
        :agent_info => owner && owner.agent,
        :group => group.nil? ? {} : {
              id: group.id,
              name: group.name,
              workspace_id: group.workspace_id,
              user_ids: group.agents.ids # triggers a db query
        }
    }
  end 

  # Added to send approval mail to department head and reporting manager
  def department_head
    self.department.head if self.department
  end

  def actual_requester
    self.requester
  end

  def send_data_to_services
    self.update_es_index
    self.publish_to_rabbitmq("change","update",model_changes)
  end

  def url_protocol
    if self.department && self.department.portal_url
      self.department.portal.ssl_enabled? ? 'https' : 'http'
    else
      account.url_protocol
    end
  end

  def risk_hash
    {id: risk, name: risk_type}
  end

  def change_type_hash
    {id: change_type, name: change_type_name}
  end

  def approval_hash
    {id: approval_status, name: approval_status_name}
  end

  def parse_model_changes(_changes)
    project = _changes.delete(:project_properties)
    if _changes[:requester_id]
      requester_name = self.requester ? self.requester_name : NONE
      _changes[:requester_name] = [DONT_CARE_VALUE, requester_name]
    end
    _changes[:risk_name] = [DONT_CARE_VALUE, self.send(:risk_type)] if _changes[:risk]
    _changes[:priority_name] = [DONT_CARE_VALUE, self.send(:priority_name)] if _changes[:priority]
    _changes[:impact_name] = [DONT_CARE_VALUE, self.send(:impact_name)] if _changes[:impact]
    _changes[:change_type_name] = [DONT_CARE_VALUE, self.send(:change_type_name)] if _changes[:change_type]
    if _changes[:status]
      statuses = Itil::Status.itil_status_names_as_hash_from_cache(account, 'change'.freeze)
      _changes[:status_name] = [DONT_CARE_VALUE, statuses[_changes[:status][1]]]
    end
    if _changes[:approval_status]
      _changes[:approval_status] = [DONT_CARE_VALUE,
        { id: _changes[:approval_status][1], name: Itil::Approval.translate_status_by_key(_changes[:approval_status][1]) } ]
    end
    _changes[:department_name] = [DONT_CARE_VALUE, department_name ? department_name : NONE] if _changes[:department_id]
    if _changes[:group_id]
      grp_name = _changes[:group_id][1].nil? ? NONE : group_name
      _changes[:group_name] = [DONT_CARE_VALUE, grp_name]
    end
    if _changes[:owner_id]
      agent_name = _changes[:owner_id][1].nil? ? NONE : owner_name
      _changes[:owner_name] = [DONT_CARE_VALUE, agent_name]
    end
    if _changes[:release_id]
      action = _changes[:release_id][0] ? :detached : :attached
      associated_release = release || Account.current.releases.find_by(id: _changes[:release_id][0])
      _changes[action] = { type: 'release'.freeze, display_id: associated_release.display_id, subject: associated_release.subject }
      _changes.delete(:release_id)
    end
    if _changes[:project_id]
      action = _changes[:project_id][0] ? :detached : :attached
      _changes[action] = { type: 'project'.freeze, display_id: project[:display_id], title: project[:title] }
      _changes.delete(:project_id)
    end
    if _changes[:change_window_id]
      window_name = change_window_name.present? ? change_window_name : NONE
      _changes[:maintenance_window_name] = [DONT_CARE_VALUE, window_name]
      _changes.delete(:change_window_id)
    end
    _changes[:category] = [DONT_CARE_VALUE, _changes[:category][1]] if _changes[:category]
    _changes[:sub_category] = [DONT_CARE_VALUE, _changes[:sub_category][1]] if _changes[:sub_category]
    _changes[:item_category] = [DONT_CARE_VALUE, _changes[:item_category][1]] if _changes[:item_category]
    _changes[:planned_start_date] = [DONT_CARE_VALUE, (_changes[:planned_start_date][1] || NONE)] if _changes[:planned_start_date]
    _changes[:planned_end_date] = [DONT_CARE_VALUE, (_changes[:planned_end_date][1] || NONE)] if _changes[:planned_end_date]
    _changes[:planned_effort] = [DONT_CARE_VALUE, (_changes[:planned_effort][1] || NONE)] if _changes[:planned_effort]
    process_custom_field_changes(_changes) if _changes[:custom_field_changes]
    _changes[:workspace_name] = [DONT_CARE_VALUE, workspace.name] if _changes.key?(:workspace_name)
    _changes
  end

  def push_association_to_central(central_changes)
    @central_changes = central_changes
    push_to_central_v2
  end
  #used for API Change V2
  def self.filter_conditions(change_filter = nil, current_user = nil)
    {
      default: {
        conditions: { deleted: false }
      },
      deleted: {
        conditions: { deleted: true },
      },
      my_open: {
        conditions: { status: OPEN,  owner_id: [nil,current_user.try(:id)], deleted: false }
      },
      unassigned:{
        conditions:{owner_id: nil, deleted: false}
      },
      closed:{
        conditions:{ status: CLOSED, deleted: false}
      },
      release_requested:{
        conditions:{status: PENDING_RELEASE, deleted: false}
      },
      requester_id: {
        conditions: { requester_id: change_filter.try(:requester_id), deleted: false }
      },
      updated_since: {
        conditions: ['itil_changes.updated_at >= ? AND itil_changes.deleted = false', change_filter.try(:updated_since).try(:to_time).try(:utc)]
      }
    }
  end

  def approval_locked?
    self.get_frozen_fields.include?(Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][1])
  end

  def description_locked? # to get the no 10 of description exactly
    get_frozen_fields.include?(workspace.change_fields_from_cache.detect { |f| f.field_type == 'default_description' }.id)
  end

  def wf_maintenance_window # rechecking here because of update action made on change when a change window is associated
    change_window && (!(criteriums = change_window.change_event.criteria) or criteriums.all? { |c| evaluate_condition(self, c) })
  end

  def wf_blackout_window
    blackout_window.present?
  end

  def changes_count_in_associated_maintenance_window
    change_window ? (change_window.visible_changes.count.to_i - 1) : 0
  end

  def maintenance_window_breached?
    return false unless change_window.present? && planned_start_date.present? && planned_end_date.present?
    (Time.zone.parse(planned_start_date.to_s).utc < change_window.start_time.utc) || (Time.zone.parse(planned_end_date.to_s).utc > change_window.end_time.utc)
  end

  def calendar_sync_integration_enabled?(installed_app)
    (installed_app.name == 'office365' || Account.current.calendar_integration?) && installed_app.configs_allow_changes
  end

  def nth_level_approval_members(level_id)
    approvals.nth_level(level_id).collect { |approval| approval.member.name }
  end

  def to_search_count_es_json
    Change::ChangeBlueprint.render_as_hash(self, view: :change_search_count).merge(count_custom_fields).to_json
  end

  def services_details
    @impacted_services_details ||= cmdb_config_items_hash(config_service_items)
  end

  def config_item_details
    @config_item_details ||= Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService.new(id, :change).call
  end

  def lookup_field_values_hash
    @lookup_field_values_hash ||= Itil::ChangeAdditionalData.column_names.map { |v| v if v =~ /^lf_bigint/ or v =~ /^gf_lf_bigint/ }.compact.each_with_object({}) do |column_name, hsh|
      modified_column_name = column_name.gsub('bigint', 'string').to_sym
      hsh[modified_column_name] = multi_select_hash[:lookup_hash][modified_column_name]
    end
  end

  def approval_status_updated_by_workflow?
    Thread.current[:workspace_evaluate_on].present? && saved_change_to_approval_status? && saved_changes[:approval_status].last != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
  end

  def collect_properties_v2(options = {})
    params = super
    system_changes = params.dig(:central_changes, :system_changes)
    if @system_cancelled_approvals.present? && system_changes.present?
      system_approval_update = system_changes.detect { |system_change| system_change.dig(:changes, :approval_status).present? }
      return params if system_approval_update.blank?
      system_approval_update[:changes][:system_cancelled_approvals] = @system_cancelled_approvals
    end
    params
  end

  def devops_push_to_central(params)
    push_to_central_v2(params)
  end

  def send_to_esv2(force_count_write = true)
    super(force_count_write)
  end

  def es_force_count_write?
    true
  end

  def change_association_fields
    Change::ChangeBlueprint.render_as_hash(self, view: :association_search_fields)
  end

  def custom_planning_field_hash
    workspace.send("change_planning_fields_from_cache").each_with_object([]) do |field, arr|
      next if field.field_type.starts_with?('default_'.freeze) # we need to consider only custom planning fields.
      arr.push({
        name: field.name,
        column: field.column_name,
        label: field.label,
        value: send(field.name).try(:description),
        type: field.field_type
      })
    end
  end

  def incidents
    Rails.logger.info('change-incidents association triggered')
    super
  end

  def incidents_caused
    Rails.logger.info('change-incidents_caused association triggered')
    super
  end

  def problems
    Rails.logger.info('change-problems association triggered')
    super
  end

  def requester_vip
    requester.vip_user
  end

  def devops_work_items_count
    devops_entities_count(:work_item)
  end

  def devops_pull_requests_count
    devops_entities_count(:pull_request)
  end

  def devops_pipeline_runs_count
    devops_entities_count(:pipeline_run)
  end

  def devops_entities_count(entity_type)
    devops_response = DevopsPlatform::DevopsService.new(:index, id, {entity_type: entity_type}).call
    devops_response.dig('meta', 'count')
  rescue => e
    Rails.logger.info("Error in getting devops entities count for Change ID: #{id} - #{e.message}")
    NewRelic::Agent.notice_error(e)
    0
  end

  def associated_project_items_count(fr_type)
    associated_items = Account.current.installed_app_data("freshrelease").integrated_resources.where(local_integratable_id: display_id, local_integratable_type: self.class.name)
    count = 0
    case fr_type
    when :issue
      count = associated_items.where("remote_integratable_id LIKE ?", "%-%").size
    when :project
      count = associated_items.where("remote_integratable_id NOT LIKE ?", "%-%").size
    end
    count
  end

  def set_sla_violation_flag(**options)
    begin
      change_state.sla_violated = sla_violated?

      return unless change_state.sla_violated_changed?

      sla_violated = change_state.changes[:sla_violated][1]
      change_state.update_columns(sla_violated: change_state.sla_violated) if options[:sneaky_save]

      if sla_violated
        @model_changes ||= {}
        @model_changes[:sla_violated] = change_state.sla_violated
        trigger_system_workflow_event(**options) if options[:manual_workflow_trigger]
      end
    rescue => e
      Rails.logger.info("Error in setting SLA violation flag for Change ID: #{id} - #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def sla_violated?
    due_by.present? && ((change_state.closed_at || Time.zone.now) > due_by)
  end

  def enqueue_risk_assessment_worker
    return if skip_risk_assessment?
    SidekiqWorker.enqueue(Change::RiskAssessmentWorker, { change_id: id, account_id: account_id, enqueued_at: updated_at.to_f })
  end

  def skip_risk_assessment?
    risk_calculated_by_policy_computation.nil? ? false : risk_calculated_by_policy_computation
  end

 private

  def enqueue_risk_assessment
    return if closed? || deleted? || previous_changes.except('updated_at').empty?
    enqueue_risk_assessment_worker
  end

  def default_fup_limit
    50
  end

  def logged_user_initial?
    User.current && User.current.id != requester_id
  end

  def set_current_tenant
    ActsAsTenant.current_tenant = Account.current
  end

  def es_v2_columns
    @@es_columns ||= Itil::ChangeCustField.column_names.select { |v| v =~ /_ch_/ } << (:multi_select_changes)
  end

  def global_es_v2_columns
    @@es_global_columns ||= Itil::ChangeField::GLOBAL_FIELD_COLUMNS.slice(:custom_number, :custom_date, :custom_decimal).values.flatten.uniq
  end

  def count_cluster_columns
    @@count_cluster_columns_v2 ||= Itil::ChangeCustField.column_names.select { |v| v =~ /(string_ch_|datetime_ch_|boolean_ch_|long_ch_|decimal_ch_)/ }
  end

  def global_count_cluster_columns
    @@global_count_cluster_columns_v2 ||= Itil::ChangeField::GLOBAL_FIELD_COLUMNS.slice(:custom_checkbox, :custom_date, :custom_dropdown, :custom_number, :custom_decimal).values.flatten.uniq
  end

  def count_es_columns
    @@count_es_change_columns ||= [:category, :sub_category, :item_category, :multi_select_changes, :additional_data_changes].concat(count_cluster_columns.map(&:to_sym)).concat(COUNT_INDEXED_FIELDS)
  end

  def set_default_values
    self.change_type ||= (Itil::ChangeTypeUtils.enabled_type_ids.min || TYPE_KEYS_BY_TOKEN[:minor])
    self.subject ||= ''
    self.priority ||= PRIORITY_KEYS_BY_TOKEN[:low]
    self.impact ||= IMPACT_KEYS_BY_TOKEN[:low]
    self.risk ||= RISK_KEYS_BY_TOKEN[:low]
  end

  def set_default_status
    self.status = OPEN unless Itil::Status.status_names_by_key(account, "change").value?(status) or change_status&.deleted?
  end

  def reload_change
    self.reload if display_id.nil?
  end

  def cancel_approvals
    return if Account.current.approvals_writes_to_service?

    system_cancelled_approvals = []
    latest_approvals.requested_approvals.each do |approval|
      approval.cancel!
      system_cancelled_approvals.push({ member_name: [DONT_CARE_VALUE, approval.member.name], member_id: [DONT_CARE_VALUE, approval.member_id] }) if approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
    end
    return if system_cancelled_approvals.blank?
    @system_cancelled_approvals = system_cancelled_approvals
  end

  def automator_triggered_approval_status_update
    return if @changes_saved&.dig(:approval_status).blank?

    result = workflow_approval_status_update_api
    unless result.success?
      handle_failure(result)
      return
    end

    system_cancelled_approvals = fetch_system_cancelled_approvals(result)
    return if system_cancelled_approvals.blank?

    @system_cancelled_approvals = system_cancelled_approvals.flatten
  end

  def handle_failure(result)
    handler = ::Workflow::Exceptions::ExceptionHandler.new(:Approval)
    handler.handle_grpc_failure(result)
  end
  
  def set_change_state
    build_change_state unless change_state
    change_state.account_id = account_id
    change_state.assigned_at = Time.zone.now if owner_id
    change_state.planning_at = Time.zone.now if planning?
    change_state.approval_at = Time.zone.now if awaiting_approval?
    change_state.pending_release_at = Time.zone.now if pending_release?
    change_state.pending_review_at = Time.zone.now if pending_review?
    change_state.closed_at = Time.zone.now  if closed?
    change_state.status_updated_at = Time.zone.now
    change_state.sla_timer_stopped_at = Time.zone.now if sla_service.sla_enabled_for_self? && sla_service.sla_timer_off?(status)
  end

  def update_change_state
    change_state.assigned_at = Time.zone.now if (model_changes.key?(:owner_id) && owner && !change_state.assigned_at)

    if model_changes.key?(:status)

      if reopened_now?
        change_state.closed_at = nil
        change_state.pending_review_at = nil
        change_state.pending_release_at = nil
        change_state.approval_at = nil
        change_state.planning_at = nil
      elsif back_to_planning?
        change_state.closed_at = nil
        change_state.pending_review_at = nil
        change_state.pending_release_at = nil
        change_state.approval_at = nil
      elsif back_to_approval?
        change_state.closed_at = nil
        change_state.pending_review_at = nil
        change_state.pending_release_at = nil
      elsif back_to_pending_release?
        change_state.closed_at = nil
        change_state.pending_review_at = nil
      elsif back_to_pending_review?
        change_state.closed_at = nil
      end

      # reset resolution_time
      change_state.resolution_time_by_bhrs = nil if !sla_service.sla_enabled_for_self? && !closed? # older flow should retain

      change_state.planning_at = Time.zone.now if planning?
      change_state.approval_at = Time.zone.now if awaiting_approval?
      change_state.pending_release_at = Time.zone.now if pending_release?
      change_state.pending_review_at = Time.zone.now if pending_review?
      if closed?
        change_state.closed_at = Time.zone.now
        change_state.set_resolution_time_by_bhrs unless sla_service.sla_enabled_for_self?
      end
      sla_service.sla_timer_off?(status) ? change_state.sla_timer_stopped_at ||= Time.zone.now : change_state.sla_timer_stopped_at = nil if sla_service.sla_enabled_for_self?
      change_state.status_updated_at = Time.zone.now
    end

    # Only persist when sla_violated becomes false; when true, SLA worker will set it
    set_sla_violation_flag if change_state.sla_violated && !sla_violated?
    change_state.save
  end

  def update_change_window
    return if change_window_id.nil?
    self.skip_lifecycle_validation = true
    change_window = self.change_window
    self.planned_start_date = change_window.start_time.utc
    self.planned_end_date = change_window.end_time.utc
  end

  def detach_incidents
    Itil::MultiAssociationService.call(base_item: self, associated_items: incidents_attribute_for_getter, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :unlink)
    Itil::MultiAssociationService.call(base_item: self, associated_items: incidents_caused_attribute_for_getter, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket_cause], action: :unlink)
  end

  def detach_cab_meetings
    self.cab_agenda.destroy_all  unless self.cab_agenda.blank?
  end

  def detach_problems
    Itil::MultiAssociationService.call(base_item: self, associated_items: problems_attribute_for_getter , associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
  end

  def generate_activity_hash
  {
  :initial => {:owner => requester, :description => 'itil.activities.change.new_change.long',
    :short_desc => 'itil.activities.change.new_change.short', :activity_data => {}},
  :logged_user_initial => {:owner => User.current, :description => 'itil.activities.change.logged_user_change.long',
    :short_desc => 'itil.activities.change.logged_user_change.short', 
    :activity_data => {'eval_args' => {'responder_path' => ['responder_path',{'id' => requester.try(:id), 'name' => requester.try(:name)}]}}},
  status: {owner: User.current, description: 'itil.activities.change.status_change.long',
    :short_desc => 'itil.activities.change.status_change.short',
    :activity_data => {'status_name' => status_name}},
  priority: {owner: User.current, description: 'itil.activities.change.priority_change.long',
    :short_desc => 'itil.activities.change.priority_change.short',
    :activity_data => {'priority_name' => priority_name}},
  :deleted => {:owner => User.current, :description => (
    deleted ? 'itil.activities.change.deleted.long' : 'itil.activities.change.restored.short'),
    :short_desc => (deleted ? 'itil.activities.change.deleted.short' : 'itil.activities.change.restored.short'),
    :activity_data => {'change_id' => display_id}},
  :owner_id => {:owner => User.current, :description => (
    owner ? ((model_changes[:owner_id] && model_changes[:owner_id][0].nil?) ? 'itil.activities.change.assigned.long' :
      'itil.activities.change.reassigned.long') : 'itil.activities.change.assigned_to_nobody.long'),
    :short_desc => owner ? 'itil.activities.change.assigned.short' : 'itil.activities.change.assigned_to_nobody.short',
    :activity_data => owner ? {'eval_args' => {'responder_path' => ['responder_path',
        {'id' => owner.id, 'name' => owner.name}]}} : {}},
  :release_id => {:owner => User.current, :description => (
      release_id ? 'itil.activities.change.linked_to_release.long' : 'itil.activities.change.detached_from_release.long'),
      :short_desc => (release_id ? 'itil.activities.change.linked_to_release.short' : 'itil.activities.change.detached_from_release.short'),
      :activity_data => {},
      :self_log_hash => {
        :short_desc => (release_id ? 'itil.activities.releases.linked_to_change.short' : 'itil.activities.releases.detached_from_change.short'),
        :activity_data => {}
        }},
  :department_id => {:owner => User.current, :description => msp_content('itil.activities.problem.department_update.long'),
                  :short_desc => msp_content('itil.activities.problem.department_update.short'),
                  :activity_data => {'name' => department.try(:name).presence || 'none'}},
  impact: {owner: User.current, description: 'itil.activities.change.impact_change.long',
    :short_desc => 'itil.activities.change.impact_change.short',
    :activity_data => {'impact_name' => impact_name}},
  risk: {owner: User.current, description: 'itil.activities.change.risk_type_change.long',
    :short_desc => 'itil.activities.change.risk_type_change.short',
    :activity_data => {'risk_type' => risk_type}},
  change_type: {owner: User.current, description: 'itil.activities.change.change_type_change.long',
    :short_desc => 'itil.activities.change.change_type_change.short',
    :activity_data => {'change_type_name' => change_type_name}},
  :group_id => {:owner => User.current, :activity_data => {'group_name' => group_name}}.merge!(get_field_desc(:group)),
  planned_start_date: { owner: User.current,
                          activity_data: {'eval_args' => {'start_date' => ['format_date_for_activity', planned_start_date.to_i]}}
                         }.merge!(get_field_desc(:planned_start_date)),
  planned_end_date: { owner: User.current,
                        activity_data: {'eval_args' => {'end_date' => ['format_date_for_activity', planned_end_date.to_i]}}
                       }.merge!(get_field_desc(:planned_end_date)),
  planned_effort: { owner: User.current, activity_data: { 'planned_effort' => planned_effort }}.merge!(get_field_desc(:planned_effort))
  }.merge!(category_activity_hash)
  end

  def get_field_desc field
      value_present = send(field).present?
      desc = "itil.activities.change.#{field}_change"
      {description: value_present ? ((Account.current.change_fields_rename? && field != :group) ? "itil.activities.change_field_activities.#{field}_change.long" : desc + ".long") : desc + ".long_none",
       :short_desc => value_present ? desc+".short" : desc+".short_none",}
  end

  def process_approval
    return unless previous_changes.include?(:approval_status) && Itil::Approval.is_rejected_or_approved.include?(approval_status) && status_approval.present?
    notification_type = EmailNotification::CHANGE_APPROVED_OR_REJECTED
    Itil::Notifier.send_with_sidekiq(:notify_approval_process, notification_type, self, status_approval)
    Itil::Notifier.send_with_sidekiq(:notify_approval_to_requester, notification_type, self, status_approval)
  end

  def reset_state_traversal
    update_column(:state_traversal, [status]) if saved_change_to_state_flow_id?
  end

  def store_saved_changes
    @changes_saved = saved_changes
  end

  def update_state_traversal
    self.state_traversal = (self.state_traversal.to_a << status)
  end

  def hhmm(seconds)
    seconds = 0 if seconds.nil?
    hh = (seconds/3600).to_i
    mm = ((seconds % 3600) / 60).to_i
    ss = (seconds % 60).to_i
    "#{hh.to_s.rjust(2,'0')}:#{mm.to_s.rjust(2,'0')}:#{ss.to_s.rjust(2,'0')}"
  end

  def xml_export_methods
    method_arr = [:priority_name, :status_name, :impact_name, :requester_name, :owner_name, :group_name, 
                  :assoc_release, :risk_type, :change_type_name, :approval_status_name]
    method_arr << (msp_enabled? ? :company_name : :department_name)
    method_arr
  end

  # def change_approval_status
  #   active_approvals = self.approvals.active_approvals
  #   update_approvable_status(active_approvals) if !active_approvals.blank?
  # end

  def publish_report_updates
    if @model_changes.include?(:release_id)
       @model_changes[:release_id].each do |release_id|
         if release_id.present?
           release = account.releases.find(release_id)
           # here we are pushing release update to sqs with dummy model changes,
           # if we are going to use hypertrail for Activities then we need to handle this case
           release.publish_to_rabbitmq('release', 'update', REPORTS_DUMMY_MODEL_CHANGES)
           release.send(:push_to_central_v2, release.collect_properties_v2)
         end
       end
    end
  end

  def trigger_impacted_analysis
    Account.current.itam_powered_from_device42? ? Itam::Change::ImpactedServicesAnalyzerService.call(args: @assets_added_and_removed.merge({ id: id })) :
      SidekiqWorker.enqueue(Change::ImpactedServiceAnalyser, @assets_added_and_removed.merge({ id: id }))
  end

  def analyse_impacts?
    @assets_added_and_removed&.values&.any?(&:present?)
  end

  def validate_change_type
    errors.add(:change_type, I18n.t("itil.change.change_type_error")) if changes["change_type"].present? && !Itil::ChangeTypeUtils.enabled_type_ids.include?(self.change_type)
  end

  def handle_transition_entry_action
    # will be implemented on story 4 & 5.
  end
  # rubocop:disable Style/GuardClause
  def collect_model_changes
    super

    @central_changes.merge!({description: [ DONT_CARE_VALUE, MODIFIED_FIELD ] }) if central_v2_operation.eql?(:update) && change_body && change_body.previous_changes.key?(:description)
    @central_changes[:workspace_id] = [nil, workspace_id] if !@central_changes.key?(:workspace_id) && transaction_include_any_action?([:create])
    @central_changes[:workspace_name] = workspace.name if @central_changes.key?(:workspace_id) && workspace.present?
    @central_changes.merge!(@assets_associated) if @assets_associated
    @central_changes.merge!(@services_associated) if @services_associated
    @central_changes.merge!({custom_field_changes: self.custom_field.previous_changes}) if self.custom_field.previous_changes.present?
    human_readable_planned_effort_in_model_changes

    if (ms_data = @central_changes.delete(:multi_select_changes)).present?
      @central_changes[:custom_field_changes] ||= {}
      @lookup_field_changes ||= []
      @data_source_values ||= {}
      ms_data.each do |f_name, multi_data|
        field = workspace.memoized_all_change_multi_select_fields[f_name]
        next unless field.present? && ms_data[f_name].present?
        if field.multi_select_field?
          choices = field.change_picklist_value_from_cache
          old_values = choices.map { |f| f[:value] if f[:display_id].in?(multi_data.first) }.compact
          new_values = choices.map { |f| f[:value] if f[:display_id].in?(multi_data.last) }.compact
          @central_changes[:custom_field_changes].merge!(field.column_name => [old_values, new_values])
        elsif field.all_lookup_field?
          field_column = field.column_name
          field_data = ms_data[field_column] if field.multi_lookup_field? && ms_data && ms_data[field_column].present?
          field_data = lookup_field_data[field_column] if field.lookup_field? && lookup_field_data && lookup_field_data[field_column].present?
          lookup_field_central_changes(field, field_data) if field_data.present?
        end
      end
    end
    if (additional_data_changes = @central_changes.delete(:additional_data_changes)).present?
      @central_changes[:custom_field_changes] ||= {}
      @lookup_field_changes ||= []
      @data_source_values ||= {}
      additional_data_changes.each do |f_name, lookup_data|
        field = workspace.memoized_all_change_fields_by_colname[f_name.to_s]
        next unless field.present? && lookup_data.present?
        if field.is_a?(Itil::ChangeField) && field.lookup_field?
          lookup_field_central_changes(field, lookup_data)
        elsif field.global_field?
          @central_changes[:custom_field_changes].merge!({f_name => lookup_data})
        end
      end
    end
    @central_changes[:group_workspace_id] = group.workspace_id if @central_changes.key?(:group_id) && group.present?
    if @lookup_field_changes.present? && @data_source_values.present?
      @central_changes[:custom_field_changes] ||= {}
      lookup_field_values_central('change')
    end
    if @central_changes.key?(:sla_policy_id)
      @central_changes.delete(:sla_policy_id)
      @central_changes.merge!({sla_policy: sla_policy_hash}) unless sla_policy_hash.empty?
    end
    if @central_changes.key?(:business_calendar_id)
      @central_changes.delete(:business_calendar_id)
      @central_changes.merge!({business_calendar: business_calendar_hash}) unless business_calendar_hash.empty?
    end
    @central_changes.delete(:due_by) if ignore_due_by_activity?
    merge_change_risk_policy_activity_into_central_changes! if Account.current&.itsm_change_risk_mgmt? && risk_calculated_by_policy_computation
  end
  # rubocop:enable Style/GuardClause

  def collect_model_changes_for_webhook
    super
    @central_changes_for_webhook.merge!(@central_changes.slice(:description))
    @central_changes_for_webhook.delete(:release_id)
    convert_col_name_to_human_read_map_in_webhook_payload(COL_NAME_TO_HUMAN_READ_MAP)
  end

  def process_custom_field_changes _changes
    custom_field_changes = _changes[:custom_field_changes]
    change_field_names = custom_field_changes.keys
    change_field_values_hash = {}
    change_field_names.each { |field_key| change_field_values_hash.merge!(field_key => _changes.delete(field_key)) }
    change_fields = workspace.change_fields_from_cache
    change_fields.concat(change_fields.map(&:nested_fields).flatten)
    filtered_change_fields = change_fields.select { |cf| change_field_names.include?(cf.column_name.to_sym) if cf.column_name }
    field_changes = []
    filtered_change_fields.each do |field|
      changed_val = MODIFIED_FIELD if field.field_type.to_sym.eql?(:custom_text) || field.field_type.to_sym.eql?(:custom_paragraph)
      changed_val = changed_val || custom_field_changes[field.column_name.to_sym][1] || NONE
      changed_val = NONE if changed_val.blank? && field.global_field?
      nullified = change_field_values_hash[field.column_name.to_sym].last.blank?
      if field.multi_select_field?
        deleted_ids = change_field_values_hash[field.column_name.to_sym][0] - change_field_values_hash[field.column_name.to_sym][1]
        field_changes << {}.tap do |field_hash|
          field_hash[:id] = field.id
          field_hash[:name] = field.label
          field_hash[:value] = custom_field_changes[field.column_name.to_sym]
          field_hash[:deleted_ids] = deleted_ids
          field_hash[:nullified] = nullified if nullified
          field_hash[:api_name] = field.field_display_name
        end
      elsif field.all_lookup_field?
        lookup_change = custom_field_changes[field.column_name.to_sym]
        lookup_change[:value][1] = NONE if lookup_change[:value][1].nil?
        lookup_change[:api_name] = field.field_display_name # setting api_name for the marketplace central events
        field_changes << lookup_change
      else
        old_val = %w(custom_text custom_paragraph).include?(field.field_type) ? DONT_CARE_VALUE : (custom_field_changes[field.column_name.to_sym][0] || NONE)
        field_changes << {}.tap do |field_hash|
          field_hash[:id] = field.id
          field_hash[:name] = field.label
          field_hash[:value] = [old_val , changed_val]
          field_hash[:nullified] = nullified if nullified
          field_hash[:api_name] = field.field_display_name
        end
      end
    end
    _changes.delete(:custom_field_changes)
    _changes[:custom_fields] = field_changes
  end

  def save_custom_field_changes
    if custom_field&.changes.present?
      @model_changes.merge!(custom_field.changes.symbolize_keys)
      should_update_timestamp = true
    end
    if multi_select_values.present?
      multi_select_changes = multi_select_values.model_changes
      if multi_select_changes.present?
        @model_changes[:multi_select_changes] = multi_select_changes
        @model_changes.merge!(multi_select_changes.symbolize_keys)
        should_update_timestamp = true
      end
    end
    if additional_data&.changes.present?
      additional_data_changes = additional_data.changes.except('account_id')
      @model_changes[:additional_data_changes] = additional_data_changes
      @model_changes.merge!(additional_data_changes.symbolize_keys)
      should_update_timestamp = true
    end
    self.updated_at = Time.zone.now if !updated_at_changed? && should_update_timestamp
    @model_changes
  end

  def form_dates
    super
    # restricting to 1991 as most cities by than had been formed with thier time zones
    errors.add(:planned_start_date, I18n.t("itil.change.fields.planned_field_date_year_error",  year: MIN_PLANNED_YEAR_ALLOWED )) if planned_start_date_changed? && planned_start_date.present? && planned_start_date.year < MIN_PLANNED_YEAR_ALLOWED
    errors.add(:planned_end_date, I18n.t("itil.change.fields.planned_field_date_year_error",  year: MIN_PLANNED_YEAR_ALLOWED )) if planned_end_date_changed? && planned_end_date.present? && planned_end_date.year < MIN_PLANNED_YEAR_ALLOWED
  end

  def nullify_wf_event_id
    return if wf_event_id.nil? && workflow_event&.additional_config&.dig(:type) != Helpdesk::Initializers::WfBase::SPECIAL_NODE_TYPES_BY_VALUE['approval']
    update_column(:wf_event_id, nil) # using update column for nullify wf_event_id to avoid change callbacks
  end

  def note_scoper(change)
    agent_change_access?(change) ? notes : notes.public_note
  end

  def sla_policy_hash
    {} if sla_policy.nil?
    sla_policy_value = { id: sla_policy.id, name: sla_policy.name }
    sla_policy_value[:workspace_id] = sla_policy.workspace_id
    sla_policy_value
  end

  def business_calendar_hash
    {} if business_calendar.nil?
    business_calendar_hash = {id: business_calendar.id, name: business_calendar.name}
    business_calendar_hash[:workspace_id] = business_calendar.workspace_id
    business_calendar_hash
  end

  def count_custom_fields
    @count_custom_fields ||= begin
      ms_hash = { custom_multi_select_dropdown_with_tags: multi_select_hash[:ids], custom_multi_select_dropdowns: multi_select_hash[:values], custom_multi_select_dropdowns_field_ids: multi_select_hash[:filled_field_ids] }
      ms_hash.merge!(lookup_field_values_hash)
      ms_hash.merge!(field_attributes(count_cluster_columns, global_count_cluster_columns))
    end
  end

  def workflow_approval_status_update_api
    ::Approval::ApprovalActionService.call(
      params: { approval_status: approval_status },
      parent_obj: self,
      options: { client_type: :private },
      action: :workflow_approvable_status_update
    )
  end

  def fetch_system_cancelled_approvals(result)
    approvals_response = result.response[:approvals]
    return if approvals_response.blank?

    ::Approval::Record::List.call(response: approvals_response).map do |approval|
      { member_name: [DONT_CARE_VALUE, approval.member.name], member_id: [DONT_CARE_VALUE, approval.member_id] }
    end
  end

  # When approval status is changed, workflow job will be enqueued to execute workflow, configured with Approval status event.
  # If current active chains approval sets are waiting for approval event, then workflows should not be enqueued. Instead, the
  # workflow waiting for Approval event should resume
  def skip_workflow_execution?
    skip_workflow_execution.nil? ? false : skip_workflow_execution
  end

  def bulk_cancel_requested_approvals
    ::Approval::ApprovalActionService.call(parent_obj: self, action: :cancel_requested_approvals)
  end

  def cancel_requested_approvals?
    (saved_change_to_status? && closed?) || (saved_change_to_deleted? && deleted?)
  end

  def merge_change_risk_policy_activity_into_central_changes!
    ctx = risk_policy_application_context
    return if ctx.blank?

    old_risk = ctx[:previous_risk]
    new_risk = read_attribute(:risk)
    return unless old_risk && new_risk && old_risk != new_risk

    sl = schema_less_data
    risk_policy = Account.current.change_risk_policies.find_by(id: sl&.risk_policy_id)
    return nil unless risk_policy

    policy_hash = {
      id: risk_policy.id,
      name: risk_policy.name,
      workspace_id: risk_policy.workspace_id
    }

    profile_id = sl.risk_profile_id
    if profile_id.present?
      profile = Account.current.risk_profiles.find_by(id: profile_id)
      policy_hash[:risk_profile] = { id: profile.id, name: profile.name } if profile
    end

    payload = { policy: policy_hash }
    merge_change_risk_policy_deltas!(payload, ctx)

    @central_changes[:change_risk_policy] = payload
  end

  def merge_change_risk_policy_deltas!(payload, ctx)
    payload[:risk] = [ctx[:previous_risk], read_attribute(:risk)]
    sl = schema_less_data
    old_score = ctx[:previous_risk_score]&.floor
    new_score = sl&.risk_score&.floor
    payload[:risk_score] = [old_score, new_score]

    details = sl&.parsed_score_details
    return unless details.is_a?(Hash)

    ps = details.dig('sources', 'risk_profile', 'score')
    payload[:profile_score] = ps.floor unless ps.nil?
  end
end
