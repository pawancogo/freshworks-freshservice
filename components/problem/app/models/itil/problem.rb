class Itil::Problem < ApplicationRecord

  include ClosureRulesUtil

  include Solution::Constants
  include Itil::ProblemConstants
  include Itil::Pcr
  include Marketplace::DataApiConcern
  include Itil::ApiCommonMethods
  include Enrichment::Constant
  include PlanningConcern
  include Workload::StatusCategoryConcern
  include Itil::TaskChangeIntegrationMethods
  include Workspace::NonArchivedScope
  include ::InstanceManagementConcerns::FairUsagePolicy
  include ApiSlaSummaryMethods
  include Sla::Public::SlaForEntity

	self.table_name = "itil_problems"

  self.primary_key = :id

	attr_accessor :changed_by_observer, :skip_closure_rules, :ticket_id_to_associate
	attr_writer :due_by_date, :due_by_time, :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time
  
  xss_sanitize only: [:subject], plain_sanitizer: [:subject]

  # Associations
  has_one :problem_cause, class_name: 'Itil::ProblemCause', dependent: :destroy
  has_one :problem_impact, class_name: 'Itil::ProblemImpact', dependent: :destroy
  has_one :problem_symptom, class_name: 'Itil::ProblemSymptom', dependent: :destroy
  has_one :problem_state, class_name: 'Itil::ProblemState', dependent: :destroy
  has_one :custom_field , class_name: 'Itil::ProblemCustField', dependent: :destroy, inverse_of: :problem
  has_one :additional_data, class_name: "Itil::ProblemAdditionalData", dependent: :destroy, inverse_of: :problem
  has_many :problem_articles, class_name: 'Itil::ProblemArticle', dependent: :destroy

  has_many :watchers, class_name: 'Itil::Watcher', as: :watchable, dependent: :destroy

	has_many :itil_tickets, class_name: 'Itil::Ticket'
  has_many :incidents, -> { where(["helpdesk_tickets.account_id = itil_tickets.account_id"]) }, 
    through: :itil_tickets, foreign_key: "problem_id", source: :ticket

  has_many :tickets_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: 'secondary_item_id', dependent: :destroy
  has_many :tickets, class_name: 'Helpdesk::Ticket', through: :tickets_mapping, source: :primary_requestable, source_type: 'Helpdesk::Ticket'

	has_description_body table_name: 'itil_problem_bodies'

  belongs_to :change, class_name: "Itil::Change"

  has_many :changes_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:change], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]).order(:id) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :itil_changes, class_name: 'Itil::Change', through: :changes_mapping, source: :primary_requestable, source_type: 'Itil::Change'

  has_many :archived_ticket_mapping, -> { where(primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:archived_ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]) }, class_name: 'Itil::ModuleMapping', foreign_key: :secondary_item_id, dependent: :destroy
  has_many :archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :archived_ticket_mapping, source: :primary_requestable, source_type: 'Helpdesk::ArchivedDB::Ticket'

  delegate :assign_customfield_values, :custom_field_names_hash, :custom_field_attribute, :custom_field_columns_hash,
    to: :custom_field, allow_nil: true

  delegate :closed_at, :resolution_time_by_bhrs, :resolution_time_by_bhrs=, :resolution_time_updated_at, :sla_timer_stopped_at, to: :problem_state, allow_nil: true

  # Used for APIs
  belongs_to :requester_only_fetch_name, -> { select([:id, :name, :email, :last_name, :delta, :deleted, :mobile, :phone, :job_title, :freshid_user_id, :location_id, :vip_user, :helpdesk_agent]) },
    class_name: 'User', foreign_key: :requester_id
  belongs_to :responder_fetch_selected_only, -> { select([:id, :name, :email, :last_name, :deleted, :mobile, :phone, :delta]).where('users.helpdesk_agent = true') },
    class_name: 'User', foreign_key: :owner_id

  belongs_to :problem_status, -> { where(custom_field_type: "Itil::ProblemField") }, 
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"

  # Search related associations
  belongs_to :itil_module_status, -> { where(custom_field_type: "Itil::ProblemField") }, 
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"
  has_one :itil_module_state, class_name: 'Itil::ProblemState'
  has_one :task_dependency, -> { where(taskable_type: 'Itil::Problem') }, class_name: 'Itil::ItTaskDependency',
    foreign_key: 'taskable_id', as: :taskable, dependent: :destroy
  delegate :tasks_dependency_type, to: :task_dependency, allow_nil: true

  # SLA related associations
  belongs_to :sla_policy, class_name: 'Helpdesk::SlaPolicy'
  belongs_to :business_calendar

  # Scopes
	scope :known_errors, -> { where(known_error: true) }
  scope :problems_for_change, -> { where(change_id: nil).order("updated_at DESC").limit(25) }
  # Added this scope to maintain consistancy while searching in link_modules_controller
  # [GENERAL] - do we really need this?
  scope :problems_for_incident, -> { where() }
  scope :unresolved, -> { where(["status not in (?)",Itil::ProblemConstants::RESOLVED_STATUSES]) }
  scope :resolved, -> { where(["status in (?)", Itil::ProblemConstants::RESOLVED_STATUSES]) }
  scope :exclude, lambda { |ids|
    return if ids.blank?
    where("itil_problems.id not in (?)", ids)
  }

	# Validations
  before_validation :set_manual_dueby, if: -> { !Account.current.problem_sla_policy_enabled? || changes.include?(:due_by) }
	before_validation :populate_requester, :set_due_by, :set_default_values
  before_validation :check_deactivated_agent?, on: :update
  validate :validate_workspace
  validate :validate_due_by, on: [:create, :update], if: :not_import?
  validates_presence_of :requester_id, message: "should be a valid email address"
  validates_inclusion_of :priority, in: PRIORITY_TOKEN_BY_KEY.keys, message: "should be a valid priority"
  validates_inclusion_of :impact, in: IMPACT_NAMES_BY_KEY.keys, message: "should be a valid impact"

  validate do
    unless skip_closure_rules
     	closure_rules_validation(self) if User.current&.agent?
    end
  end

  # Callbacks
  before_create :save_problem_state
  after_update :detach_incidents, :detach_changes, :destroy_associated_ci, if: :deleted
  after_commit :update_change_payload_to_central, if: :change_associated?
  #create is for API problem creation with change_id value set. update is through app/API.
  after_commit :reload_problem, on: :create
  after_commit :update_problem_state, :publish_change_updates, on: :update
  after_commit :detach_incidents, :detach_changes, on: :destroy, unless: :deleted
  # Calendar integration
  after_commit :create_calendar_event, on: :create, if: :owner_id
  after_commit :update_calendar_event, on: :update, unless: :deleted
  after_commit :delete_calendar_event, on: :update, if: :deleted
  after_commit :update_itil_ticket, on: :create, if: :ticket_id_to_associate?
  #nested_attributes
  accepts_nested_attributes_for :custom_field
  accepts_nested_attributes_for :additional_data
  #including rest of the associations and callbacks here
  include ::Itil::CommonMethods
  include ItilWebhook::WebhookCentralConcern
  central_publishable central_target: :problem, blueprint: Problem::ProblemBlueprint
  webhook_publishable blueprint: Problem::ProblemBlueprint, view: :public_api_show, on: [:create, :update]
  handle_sla_operations service_class: Problem::ServiceObjects::SlaService

  include FsRabbitMq::Publisher
  include ::Itil::Activities
  include ::SearchConcerns::EsIndex
  include ::Itil::Notification
  include Itil::TaskUpdatesForOlaConcern
  COUNT_INDEXED_FIELDS = [:additional_data_changes, :workspace_id, :account_id, :created_at, :deleted, :department_id, :group_id, :owner_id, :requester_id, :status, :impact, :known_error, :priority, :due_by]
  COUNT_INDEXED_METHODS = [:watcher_ids]
  COL_NAME_TO_HUMAN_READ_MAP = {
    owner_id: :agent_id }

  private_constant :COL_NAME_TO_HUMAN_READ_MAP
	# Class Methods
	class << self

		def find_by_param(token, account)
      find_by(display_id: token, account_id: account.id)
		end

    def find_all_by_param(tokens)
      where(display_id: tokens)
    end

	end

  def solution
    Solution::Article.where(["id IN (?) AND art_type = ? ", problem_articles.pluck(:article_id),
      Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent]]).first
  end

  def workaround
    Solution::Article.where(["id IN (?) AND art_type = ? ", problem_articles.pluck(:article_id),
      Solution::Constants::TYPE_KEYS_BY_TOKEN[:workaround]]).first
  end

  def department_name
    self.department.try(:name)
  end

  alias_method :company_name, :department_name

  def custom_field_attributes=(attributes)
    build_cust_field
    attributes = attributes.to_h.with_indifferent_access
    assign_customfield_values(attributes, self)
  end

  def set_default_values
    self.status = OPEN unless (Itil::Status.status_names_by_key(account,"problem").value?(self.status) or problem_status.try(:deleted?))
    self.subject ||= ''
    self.priority ||= PRIORITY_KEYS_BY_TOKEN[:low]
    self.impact ||= IMPACT_KEYS_BY_TOKEN[:low]
  end

	def set_due_by
    self.due_by = parse_date(@due_by_date, @due_by_time) unless (@due_by_date.nil? || @due_by_time.nil?)
    self.due_by ||= 2.days.from_now
  end

  def set_manual_dueby
    self.manual_dueby = true
  end

	def validate_due_by
    errors.add(:due_by, "should not be less than problem's creation date") if due_by.nil? || due_by <= (created_at || Time.zone.today)
  end

  def resolution_exists? type
    self.problem_articles.article_by_type(type).present?
  end

  %w(cause impact symptom).each do |assoc|
    define_method("problem_#{assoc}_attachments_with_id") do |attachment_id|
      send("problem_#{assoc}").attachments.find_by(id: attachment_id)
    end
  end

  def workflow_owner
    Va::Config::PROBLEM_WORKFLOW
  end

  def impact_name
    Itil::ProblemConstants.translate_impact_name(impact)
  end

  def priority_key
    PRIORITY_TOKEN_BY_KEY[priority]
  end

  def human_display_id
    "PRB-#{display_id}"
  end

  def freshness
    owner ? :reply : :new
  end

  def reopened_now?
    open? && [CLOSED, CHANGE_REQUESTED].include?(model_changes[:status][0])
  end

  def requested_again?
    (change_requested? && (model_changes[:status][0] == CLOSED))
  end

  # True when leaving the default closed status for any non-closed status (Open, Change requested, or custom active).
  def exited_closed_status?
    previous_status = model_changes.dig(:status, 0)
    previous_status == CLOSED && !closed?
  end

  def open?
   status == OPEN
  end

  def active?
    !(RESOLVED_STATUSES.include?(status))
  end

  def completed?
    RESOLVED_STATUSES.include?(status)
  end

  def change_requested?
   status == CHANGE_REQUESTED
  end

  def closed?
    status == CLOSED
  end
  alias :is_closed :closed?

  def resolution_time_bhrs
    hhmm(resolution_time_by_bhrs)
  end

  def activity_data_hash
    @data_hash ||= begin
      data_hash_value = generate_activity_hash

      data_hash_value[:change_id].merge!({ log_for: change || account.itil_changes.find_by(id: model_changes[:change_id][0])}) if model_changes.key?(:change_id)

      data_hash_value.each do |key,value|
        if value[:log_for]
          value[:activity_data].merge!(itil_comment_path_hash(value[:log_for].class.name, value[:log_for].display_id, 'problem', display_id))
          value[:self_log_hash][:activity_data].merge!(itil_comment_path_hash('problem', display_id, value[:log_for].class.name, value[:log_for].display_id)) if value.key?(:self_log_hash)
        end
      end

      data_hash_value
    end
  end

  def mail_notification
    {
      :module_created => {:notification_type => Itil::EmailNotification::PROBLEM_CREATED},
      :agent_assigned => {:notification_type => Itil::EmailNotification::PROBLEM_ASSIGNED_TO_AGENT},
      :module_closed => {:notify_agent => Itil::EmailNotification::PROBLEM_CLOSED,
              :notify_requester => Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_PROBLEM_CLOSED,
              :notify_associated_agent => Itil::EmailNotification::NOTIFY_INCIDENT_AGENT_WHEN_PROBLEM_CLOSED,
              :notify_associated_requester => Itil::EmailNotification::NOTIFY_INCIDENT_REQUESTER_WHEN_PROBLEM_CLOSED
              },
      :notify_watchers => {:linked_notification => Itil::EmailNotification::NEW_PROBLEM_ASSOCIATED_TO_CHANGE,
                          :detached_notification => Itil::EmailNotification::PROBLEM_DETACHED_FROM_CHANGE
                        }
    }
  end

  def to_s
    begin
    "#{subject} (##{human_display_id})"
    rescue ActiveRecord::MissingAttributeError
      "#{id}"
    end
  end

  def conversation(page = nil, no_of_records = 10, includes=[])
    notes.visible.newest_first.includes(includes).paginate(page: page, per_page: no_of_records)
  end

  def to_liquid
    @itil_problem_drop ||= Problem::ProblemDrop.new self
  end

  def methods_for_as_json 
    [:status_name, :impact_name, :priority_name, :requester_name, :owner_name, :group_name, :description, :assoc_change_id, :associated_assets]
  end

  def to_esv2_json
    parameters = {
              root: false,
              tailored_json: true,
              only: [:workspace_id, :account_id, :subject, :display_id, :owner_id, :group_id, :requester_id, :deleted, :created_at, :updated_at, :department_id, :status, :impact, :known_error, :priority],
              methods: [ :human_display_id, :description, :requester_details, :problem_cause_desc, :problem_impact_desc, :problem_symptom_desc, :watcher_ids ]
            }
    parameters[:only] << :category << :sub_category << :item_category if account.features_included?(:default_category)
    if additional_data.present?
      parameters[:methods] << :custom_global_dropdowns_tags << :custom_global_dropdowns_values << :custom_global_paragraphs << :custom_global_boolean_tags
    end
    as_json(parameters).merge(attachments: es_v2_attachments).merge(change_id: changes_attribute_for_getter(skip_multiple: true)).merge(field_attributes).to_json
  end

  def es_v2_attachments
    attachments.map(&:content_file_name)
  end

  %w(problem_cause problem_impact problem_symptom).each do |item|
    define_method("#{item}_desc") do
      self.send("#{item}").try(:description)
    end
  end

  def list_changes(skip_multiple: false)
    if !skip_multiple
      itil_changes.exclude_archived_ws
    else
      itil_changes.exclude_archived_ws.first
    end
  end

  def list_incidents
    tickets.exclude_archived_ws
  end
  alias_method :list_all_incidents, :list_incidents

  def changes_attribute_for_getter(attribute_type: :id, skip_multiple: false)
    results = list_changes(skip_multiple: skip_multiple)
    results.try(:map) { |obj| obj.send(attribute_type) } || results.try(attribute_type)
  end

  def incidents_attribute_for_getter(attribute_type: :id)
    list_incidents.map(&attribute_type)
  end

  def method_missing(method, *args, &block)
    begin
      super
    rescue NoMethodError => e
      create_custom_field unless custom_field # hack to avoid errors in show page of a problem for which there is no custom field entry
      return custom_field_attribute(method, args, self) if custom_field_names_hash.include?(method.to_s.chomp("=").chomp("?"))
      raise e
    end
  end

  def to_xml(options = {})
     options[:indent] ||= 2
      xml = options[:builder] ||= Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => options[:include],:except => [:account_id, :priority, 
        :status, :impact], :methods => xml_export_methods) do |xml|

        xml.custom_field do
          Workspace.current.problem_fields.visible.custom_fields.includes(:nested_fields).each do |field|
            begin
              value = send(field.name) 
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

  # Export Related Methods Begin

  def assoc_change
    changes_attribute_for_getter(attribute_type: :subject, skip_multiple: true)
  end

  def assoc_change_id
    changes_attribute_for_getter(attribute_type: :display_id, skip_multiple: true)
  end

  def assoc_changes
    changes_attribute_for_getter(attribute_type: :subject)
  end

  def assoc_changes_ids
    changes_attribute_for_getter(attribute_type: :display_id)
  end

  def view_privilege_key
    :view_problems
  end

  def edit_privilege_key
    :edit_problems
  end

  def impact_hash
    {
        id: impact,
        name: impact_name
    }
  end

  def parse_model_changes(_model_changes)
    if _model_changes.present?
      if(_model_changes[:priority])
        _model_changes[:priority_name] = [
          Enrichment::Constant::DONT_CARE_VALUE,
            priority_name
        ]
      end  
      if(_model_changes[:impact])
        _model_changes[:impact_name] = [
          Enrichment::Constant::DONT_CARE_VALUE,
            impact_name
        ]
      end
      if(_model_changes[:status])
        _model_changes[:status_name] = [
            Enrichment::Constant::DONT_CARE_VALUE,
            status_name
        ]
      end
      if _model_changes[:change_id]
        action = _model_changes[:change_id][0] ? :detached : :attached
        associated_change = change || Account.current.itil_changes.find_by(id: _model_changes[:change_id][0])
        _model_changes[action] = { type: 'change'.freeze, display_id: associated_change[:display_id], title: associated_change[:subject], id: associated_change[:id], mapping_type: "#{Itil::Change.name.demodulize.underscore}_#{Itil::Problem.name.demodulize.underscore}" }
        _model_changes.delete(:change_id)
      end
      if _model_changes[:group_id]
        grp_name = _model_changes[:group_id][1].nil? ? NONE : group_name
        _model_changes[:group_name] = [DONT_CARE_VALUE, grp_name]
      end
      if _model_changes[:owner_id]
        agent_name = _model_changes[:owner_id][1].nil? ? NONE : owner_name
        _model_changes[:owner_name] = [DONT_CARE_VALUE, agent_name]
      end
      if _model_changes[:requester_id]
        requester_name = requester ? self.requester_name : NONE
        _model_changes[:requester_name] = [DONT_CARE_VALUE, requester_name]
      end
      _model_changes[:department_name] = [DONT_CARE_VALUE, department_name ? department_name : NONE] if _model_changes[:department_id]
      _model_changes[:category] = [DONT_CARE_VALUE, (_model_changes[:category][1] || NONE)] if _model_changes[:category]
      _model_changes[:sub_category] = [DONT_CARE_VALUE, (_model_changes[:sub_category][1] || NONE)] if _model_changes[:sub_category]
      _model_changes[:item_category] = [DONT_CARE_VALUE, (_model_changes[:item_category][1] || NONE)] if _model_changes[:item_category]
      _model_changes[:planned_start_date] = [DONT_CARE_VALUE, (_model_changes[:planned_start_date][1] || NONE)] if _model_changes[:planned_start_date]
      _model_changes[:planned_end_date] = [DONT_CARE_VALUE, (_model_changes[:planned_end_date][1] || NONE)] if _model_changes[:planned_end_date]
      _model_changes[:planned_effort] = [DONT_CARE_VALUE, (_model_changes[:planned_effort][1] || NONE)] if _model_changes[:planned_effort]
      _model_changes[:workspace_name] = [DONT_CARE_VALUE, workspace.name] if _model_changes.key?(:workspace_name)
    end
    process_custom_field_changes(_model_changes) if _model_changes[:custom_field_changes]
    _model_changes
  end

  def collect_properties_v2(options = {})
    params = super(options)
    params[:central_properties].merge!("problem_activities_flag":  Account.current.problem_activities_to_central? ? true : BaseRedis.key_exists?('problem_activity_' + Account.current.id.to_s) ? true : false)
    params
  end

  def push_association_to_central(central_changes)
    @central_changes = central_changes
    push_to_central_v2
  end

  def responder_name
    responder.nil? ? I18n.t('admin.skills.index.no_agent_label') : responder.name
  end

  # used for API Problem V2
  def self.filter_conditions(problem_filter = nil, current_user = nil)
    {
        default: {
            conditions: { deleted: false }
        },
        deleted: {
            conditions: { deleted: true },
        },
        my_open: {
            conditions: { status: OPEN,  owner_id: [nil, current_user.try(:id)], deleted: false }
        },
        unassigned:{
            conditions:{owner_id: nil, deleted: false}
        },
        change_requested:{
            conditions:{status: CHANGE_REQUESTED, deleted: false}
        },
        known_error:{
            conditions:{known_error: KNOWN_ERROR, deleted: false}
        },
        closed:{
            conditions:{ status: CLOSED, deleted: false}
        },
        requester_id: {
            conditions: { requester_id: problem_filter.try(:requester_id), deleted: false }
        },
        updated_since: {
            conditions: ['itil_problems.updated_at >= ? AND itil_problems.deleted = false', problem_filter.try(:updated_since).try(:to_time).try(:utc)]
        }
    }
  end

  # Export Related Methods End

  def calendar_sync_integration_enabled?(installed_app)
    Account.current.calendar_integration? && (installed_app.configs_allow_problems && Account.current.workload_management_enabled?)
  end

  def planning_fields_for_api
    [problem_cause, problem_impact, problem_symptom]
  end

  def incidents
    Rails.logger.info('problem-incidents association triggered')
    super
  end

  def change
    Rails.logger.info('problem-change association triggered')
    super
  end

  def set_sla_violation_flag(**options)
    begin
      problem_state.sla_violated = sla_violated?

      return unless problem_state.sla_violated_changed?

      sla_violated = problem_state.changes[:sla_violated][1]
      problem_state.update_columns(sla_violated: problem_state.sla_violated) if options[:sneaky_save]

      if sla_violated
        @model_changes ||= {}
        @model_changes[:sla_violated] = problem_state.sla_violated
        trigger_system_workflow_event(**options) if options[:manual_workflow_trigger]
      end
    rescue => e
      Rails.logger.info("Error in setting SLA violation flag for Problem ID: #{id} - #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def sla_violated?
    due_by.present? && ((problem_state.closed_at || Time.zone.now) > due_by)
  end

  private

    def default_fup_limit
      50
    end

    def ticket_id_to_associate?
      return ticket_id_to_associate.present?
    end

    def update_itil_ticket
      ticket_validator = Itil::MultiAssociationValidation.new(items: ticket_id_to_associate, item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], item_column: :display_id)
      Itil::MultiAssociationService.call(base_item: self, associated_items: ticket_validator.permitted_items.map(&:id), associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link) if ticket_validator.valid?
    end
  
    def logged_user_initial?
      User.current && User.current.id != requester_id
    end

    def es_v2_columns
      @@es_columns ||= Itil::ProblemCustField.column_names.select { |v| v =~ /_pr_/ }
    end

    def global_es_v2_columns
      @@es_global_columns ||= Itil::ProblemField::GLOBAL_FIELD_COLUMNS.slice(:custom_number, :custom_date, :custom_decimal).values.flatten.uniq
    end

    def count_cluster_columns
      @@count_cluster_columns ||= Itil::ProblemCustField.column_names.select{ |v|  v =~ /string_pr_/ or v =~ /datetime_pr_/ or v =~ /boolean_pr_/}
    end

    def global_count_cluster_columns
      @@global_count_cluster_columns ||= Itil::ProblemField::GLOBAL_FIELD_COLUMNS.slice(:custom_checkbox, :custom_date, :custom_dropdown).values.flatten.uniq
    end

    def count_es_columns
      @@count_es_problem_columns ||= [:category, :sub_category, :item_category].concat(count_cluster_columns.map(&:to_sym)).concat(COUNT_INDEXED_FIELDS)
    end
      
    def not_import?
      !Thread.current["zenimport_#{self.account_id}"]
    end
    
  	def save_problem_state
			build_problem_state unless problem_state
			problem_state.account_id = account_id
    	problem_state.assigned_at = Time.zone.now if owner_id
    	problem_state.change_requested_at = Time.zone.now if change_requested?
    	problem_state.closed_at = Time.zone.now  if closed?
      problem_state.status_updated_at = Time.zone.now
      problem_state.sla_timer_stopped_at = Time.zone.now if account.problem_sla_policy_enabled? && sla_service.sla_timer_off?(status)
  	end

  	def reload_problem
	    self.reload if display_id.nil?
  	end

    def publish_change_updates
      begin
        if (model_changes.key?(:change_id) || ((deleted && !change_id.nil?)))
          change_model_changes = {:associated_problems_count=>[0,1], :skip_comparison => true}
          Thread.current[:event_uuid] = self.event_uuid
          (self.change||self.account.itil_changes.find(model_changes[:change_id][0])).publish_to_rabbitmq("change","update",change_model_changes)
        end
      rescue Exception => e
         HelpdeskReports::Logger.log("Reports - Problem count Publish Error", e)
      end
    end

  	def update_problem_state

	    problem_state.assigned_at = Time.zone.now if (model_changes.key?(:owner_id) && owner)

	    if model_changes.key?(:status)
	      if reopened_now?
	        problem_state.closed_at = nil
	        problem_state.change_requested_at = nil
	      elsif exited_closed_status?
	        problem_state.closed_at = nil
	      end
	      problem_state.change_requested_at = Time.zone.now if change_requested?
	      problem_state.closed_at = Time.zone.now if closed?
        problem_state.status_updated_at = Time.zone.now
        if account.problem_sla_policy_enabled?
          sla_service.sla_timer_off?(status) ? problem_state.sla_timer_stopped_at ||= Time.zone.now : problem_state.sla_timer_stopped_at = nil
        end
	    end

      # Only persist when sla_violated becomes false; when true, SLA worker will set it
      set_sla_violation_flag if problem_state.sla_violated && !sla_violated?
      problem_state.save if problem_state.changed?
  	end

  def detach_incidents
    Itil::MultiAssociationService.call(base_item: self, associated_items: incidents_attribute_for_getter, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :unlink)
  end

  def detach_changes
    changes_mapping.where(primary_item_id: changes_attribute_for_getter).destroy_all
  end

  # def assign_custom_fields
  #     assign_customfield_values custom_field_attributes if custom_field_attributes
  # end

  def linked_to_change?
    model_changes.key?(:change_id)
  end

  def generate_activity_hash
  {
  :initial => {:owner => requester, :description => 'itil.activities.problem.new_problem.long',
    :short_desc => 'itil.activities.problem.new_problem.short', :activity_data => {}},
  :logged_user_initial => {:owner => User.current, :description => 'itil.activities.problem.logged_user_problem.long',
    :short_desc => 'itil.activities.problem.logged_user_problem.short', 
    :activity_data => {'eval_args' => {'responder_path' => ['responder_path',{'id' => requester.try(:id), 'name' => requester.try(:name)}]}}},
  :status => {:owner => User.current, :description => 'itil.activities.problem.status_change.long',
    :short_desc => 'itil.activities.problem.status_change.short',
    :activity_data => {'status_name' => status_name}},
  :priority => {:owner => User.current, :description => 'itil.activities.problem.priority_change.long',
    :short_desc => 'itil.activities.problem.priority_change.short',
    :activity_data => {'priority_name' => priority_name}},
  :deleted => {:owner => User.current, :description => (
    deleted ? 'itil.activities.problem.deleted.long' : 'itil.activities.problem.restored.long'),
    :short_desc => (deleted ? 'itil.activities.problem.deleted.short' : 'itil.activities.problem.restored.short'),
    :activity_data => {'problem_id' => display_id}},
  :owner_id => {:owner => User.current , :description => (
    owner ? ((model_changes[:owner_id] && model_changes[:owner_id][0].nil?) ? 'itil.activities.problem.assigned.long' :
      'itil.activities.problem.reassigned.long') : 'itil.activities.problem.assigned_to_nobody.long'),
    :short_desc => owner ? 'itil.activities.problem.assigned.short' : 'itil.activities.problem.assigned_to_nobody.short',
    :activity_data => owner ? {'eval_args' => {'responder_path' => ['responder_path',
        {'id' => owner.id, 'name' => owner.name}]}} : {}},
  :change_id => {:owner => User.current, :description => (
    change_id ? 'itil.activities.problem.linked_to_change.long' : 'itil.activities.problem.detached_from_change.long'),
    :short_desc => (change_id ? 'itil.activities.problem.linked_to_change.short' : 'itil.activities.problem.detached_from_change.short'),
    :activity_data => {},
    :self_log_hash => {
      :short_desc => (change_id ? 'itil.activities.change.linked_to_problem.short' : 'itil.activities.change.detached_from_problem.short'),
      :activity_data => {}
    }
  },
    planned_start_date: { owner: User.current,
                          activity_data: {'eval_args' => {'planned_start_date' => ['format_date_for_activity', planned_start_date.to_i]}}
                         }.merge!(get_field_desc(:planned_start_date)),
    planned_end_date: { owner: User.current,
                        activity_data: {'eval_args' => {'planned_end_date' => ['format_date_for_activity', planned_end_date.to_i]}}
                       }.merge!(get_field_desc(:planned_end_date)),
   planned_effort: { owner: User.current,
                     activity_data: {'planned_effort' => planned_effort}
                   }.merge!(get_field_desc(:planned_effort)),
   group_id: {owner: User.current, activity_data: {'group_name' => group_name}}.merge!(get_field_desc(:group)),
  }.merge(category_activity_hash)
  end

  def get_field_desc(field)
    value_present = send(field).present?
    desc = "itil.activities.problem.#{field}_change"
    { description: value_present ? desc + ".long" : desc + ".long_none",
      short_desc: value_present ? desc + ".short" : desc + ".short_none" }
  end

  def xml_export_methods
    method_arr = [:priority_name, :status_name, :impact_name, :requester_name, :owner_name, :group_name, :assoc_change]
    method_arr << (msp_enabled? ? :company_name : :department_name)
    method_arr
  end

  def update_change_payload_to_central
    if destroyed?
      central_changes = { 'detached' => { type: 'problem', display_id: display_id, subject: subject, id: id, mapping_type: "#{Itil::Change.name.demodulize.underscore}_#{self.class.name.demodulize.underscore}" } }
      change.push_association_to_central(central_changes)
    else
      associated_change = change || Account.current.itil_changes.find_by(id: self.model_changes[:change_id][0])
      action = model_changes[:change_id][0] ? 'detached' : 'attached'
      central_changes = { action => { type: 'problem', display_id: display_id || reload.display_id, subject: subject, id: id, mapping_type: "#{Itil::Change.name.demodulize.underscore}_#{self.class.name.demodulize.underscore}" } }
      # reload object needed for problem with change association created via API
      associated_change.push_association_to_central(central_changes)
    end
  end

  def change_associated?
    model_changes.include?(:change_id) || (destroyed? && change)
  end

  def collect_model_changes
    super
    @central_changes.merge!({ description: [DONT_CARE_VALUE, MODIFIED_FIELD] }) if central_v2_operation.eql?(:update) && problem_body && problem_body.previous_changes.key?(:description)
    @central_changes.merge!(@assets_associated) if @assets_associated
    @central_changes.merge!({custom_field_changes: custom_field.previous_changes}) if custom_field.previous_changes.present?
    human_readable_planned_effort_in_model_changes
    collect_sla_central_changes

    if (additional_data_changes = @central_changes.delete(:additional_data_changes)).present?
      @central_changes[:custom_field_changes] ||= {}
      additional_data_changes.each do |f_name, f_value|
        field = workspace.memoized_all_problem_fields_by_colname[f_name.to_s]
        next if field.blank? && f_value.blank?
        @central_changes[:custom_field_changes].merge!({f_name => f_value})
      end
    end
    @central_changes[:group_workspace_id] = group.workspace_id if @central_changes.key?(:group_id) && group.present?
    @central_changes[:workspace_id] = [nil, workspace_id] if !@central_changes.key?(:workspace_id) && transaction_include_any_action?([:create])
    @central_changes[:workspace_name] = workspace.name if @central_changes.key?(:workspace_id) && workspace.present?
  end

  def collect_model_changes_for_webhook
    super
    @central_changes_for_webhook.merge!(@central_changes.slice(:description))
    convert_col_name_to_human_read_map_in_webhook_payload(COL_NAME_TO_HUMAN_READ_MAP)
  end

  def collect_sla_central_changes
    [:sla_policy, :business_calendar].each do |association_name|
      next unless @central_changes.delete(:"#{association_name}_id")
      hash = association_name_id_hash(association_name)
      @central_changes[association_name] = hash if hash.present?
    end
    @central_changes.delete(:due_by) if ignore_due_by_activity?
  end

  def association_name_id_hash(association_name)
    return {} if (assoc = safe_send(association_name)).blank?
    {}.tap do |h|
      h[:id] = assoc.id
      h[:name] = assoc.name
      h[:workspace_id] = assoc.workspace_id
    end
  end

  def process_custom_field_changes (_changes)
    custom_field_changes = _changes[:custom_field_changes]
    changed_field_names = custom_field_changes.keys
    changed_field_names.each { |field_key| _changes.delete(field_key) }
    problem_fields = workspace.problem_fields_from_cache
    problem_fields.concat(problem_fields.map(&:nested_fields).flatten)
    filtered_changed_problem_fields = problem_fields.select { |pf| changed_field_names.include?(pf.column_name.to_sym) if pf.column_name }
    field_changes = []
    filtered_changed_problem_fields.each do |field|
      changed_val = MODIFIED_FIELD if( field.field_type.to_sym.eql?(:custom_text) || field.field_type.to_sym.eql?(:custom_paragraph))
      changed_val = changed_val || custom_field_changes[field.column_name.to_sym][1] || NONE
      field_changes << { name: field.label, value: [ DONT_CARE_VALUE, changed_val ] }
    end
    _changes.delete(:custom_field_changes)
    _changes[:custom_fields] = field_changes
  end
end
