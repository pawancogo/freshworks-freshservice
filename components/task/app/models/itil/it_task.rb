class Itil::ItTask < ApplicationRecord

  include FormatDates
  include Itil::TaskChangeIntegrationMethods
  include FsRabbitMq::Publisher
  include Mobile::Actions::Itil::ItTask
  include ::UtilityConcerns::CentralService
  include Enrichment::Constant
  include Marketplace::DataApiConcern
  include Search::ElasticSearchIndex
  include RedisDisplayId::Enabler
  include Helpdesk::Services::ProcessSave
  include ::InfraConcerns::BigBrother
  include Workflow::Inherits::HasWorkflow
  include Va::Observer::TaskWorkflowUtil
  include Itil::SaveModelChanges
  include ::SearchConcerns::EsIndex
  include PlanningConcern
  include Itil::PermissibleTasksConcern
  include Workload::StatusCategoryConcern
  include ::ArchivalConcerns::PolymorphicAgreement
  include Workspace::NonArchivedScope
  include Workspace::Migration::TaskDataMigrationService
  include ::SearchConcerns::Esv2CentralSync
  include Itil::Public::Concerns::AssociationUpdater
  include EntityAttachmentHandling
  include Itil::ItTasksHelper
  include LookupFields::BoLookupHelper
  include Itil::JobScheduleService
  include TaskConstants
  include Utils::HtmlConverter
  include CanUpdatable
  include FormService::Formula::ModelMethods

  self.table_name = "itil_tasks"
  self.primary_key = :id

  attr_writer :due_by_date, :due_by_time, :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time
  attr_accessor :addtogoogle, :taskable_ticket_status, :taskable_system_changes, :is_dependent_task, :has_dependent_tasks, :skip_form_field_validation, :highlight_title, :highlight_description_text
  #taskable_ticket_status : Used to get the status of the ticket,if status is changed in automation rule
  xss_sanitize  only: [:title,:description], plain_sanitizer: [:title], html_sanitize: [:description]
  belongs_to_account
  belongs_to :taskable, polymorphic: true
  belongs_to :user, class_name: 'User'
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

  # [General] - test this :D
  belongs_to :owner, class_name: 'User'
  has_one :task_state, class_name: 'Itil::ItTaskStates', foreign_key: 'itil_task_id', dependent: :destroy, inverse_of: :task
  has_one :task_form, class_name: 'TaskForm', foreign_key: 'task_id', dependent: :destroy, inverse_of: :task
  has_one :itil_task_additional_data, class_name: 'Itil::ItTaskAdditionalData', foreign_key: 'task_id', dependent: :destroy, inverse_of: :task, autosave: true
  delegate :ola_policy_id, :ola_policy_id_changed?, :ola_policy_id_was, :ola_policy, :ola_policy=, :manual_ola,
           :resolution_time_by_bhrs, :escalation_level, :escalation_level=,
           :isescalated, :isescalated=, :ola_timer_stopped_at, to: :task_state, allow_nil: true
  alias_attribute :responder, :owner
  alias_attribute :subject, :title
  alias_attribute :note, :description
  alias_attribute :due_by, :due_date
  belongs_to :group, class_name: 'Group'

  has_many :integrated_resources, class_name: 'Integrations::IntegratedResource', as: 'local_integratable', 
    dependent: :destroy

  has_fields flexifield_classes: ['Itil::ItTaskFieldData', 'Itil::ItTaskTextFieldData'], form_id: 'it_task_form_id'

  can_update columns: [:owner_id],
             entity: :itil_task_additional_data,
             json_column: 'additional_data.tracking_data'

  #validations
  before_validation :set_default_values, :form_due_date, if: :project_task? || :journey_task?
  validate :valid_task_statuses?, if: :project_task?
  validate :agent_group_validation_for_api, if: :project_task?
  validates_presence_of :title, if: :project_task?
  validate :date_validation, if: :project_task?
  validate :planned_effort_value, if: :project_task?

  before_save :set_taskable_display_id, if: :project_task?
  before_save :set_closed_at, :set_action_epoch, if: :project_task? || :journey_task?
  before_save :store_model_changes
  before_create :update_resolution_time_by_bhrs
  before_create :update_dueby, if: -> { ola_enabled? && !manual_ola? }
  before_create :set_ola_timer_stopped_at, unless: :project_task?
  before_create :collect_task_state_changes, if: -> { ola_enabled? }
  before_update :update_resolution_time_by_bhrs, if: -> { condition_for_resolution_time? }
  # Skipping this callback for migrating the completed task
  before_update :update_dueby, if: -> { (ola_policy_id.present? || journey_task?) && !manual_ola? && condition_for_dueby? && !(via_ws_migration_tool? && completed?) }
  before_update :collect_task_state_changes, if: -> { ola_enabled? }
  before_update :remove_invalid_owner_id, if: :project_task?
  before_update :set_ola_timer_stopped_at, unless: :project_task?
  before_update :check_deactivated_agent?, if: :project_task?
  validate :validate_due_date_manual_override, if: -> { journey_task? }
  after_update :save_task_state, if: -> { task_state&.changed? }
  
  enable_redis_display_id key_proc: -> {
    "#{$redis_namespace}:#{Redis::RedisKeys.key(:ittask_display_id, Account.current.id)}"
  }

  after_commit :handle_task_reminder_notification, if: -> { journey_task? }
  after_commit :handle_task_unassigned_notification, if: -> { journey_task? }
  after_commit :notification_for_task_modification, on: :update, if: -> { !deleted && project_task? }
  after_commit :notify_task_group, on: :create, if: -> { group_assigned? && project_task? }
  after_commit :send_reminder_mail_on_create, on: :create, if: -> { notify_before != 0 && !zendesk_import? && (manual_ola || state_active?(status)) && project_task? }
  after_commit ->(obj) { obj.send(:update_task_count_for_reports, "create"); obj.send(:publish_auto_refresh_updates, 'create')}, on: :create
  after_commit :check_for_reminder, on: :update, if: -> { project_task? }
  after_commit ->(obj) { obj.send(:update_task_count_for_reports, "destroy"); obj.send(:publish_auto_refresh_updates, 'destroy')}, on: :update, if: :deleted
  after_commit :reload_task, on: :create
  after_commit :create_calendar_event, on: :create, if: -> { agent_assigned? && project_task? }
  after_commit :update_calendar_event, on: :update, if: -> { !deleted && project_task? }
  after_commit :delete_calendar_event, on: :update, if: -> { deleted && project_task? }
  after_commit :enqueue_callbacks_worker
  after_commit :associate_attachments, on: :update, if: -> { journey_task? && can_associate_attachments? }

  #scopes
  default_scope { where(deleted: false) }
  scope :with_deleted, -> { unscope(where: :deleted) }
  
  scope :non_completed_tasks, -> { where(["itil_tasks.status != ?", STATUS_KEYS_BY_TOKEN[:completed]]) }

  scope :completed_tasks, -> { where(status: STATUS_KEYS_BY_TOKEN[:completed]) }

  scope :unresolved, -> { where.not(status: STATUS_KEYS_BY_TOKEN[:completed]) }

  [:open, :inprogress, :completed].each {|status|
    scope "my_#{status.to_s}_tasks".to_sym, lambda {|user|
      where(owner_id: user, status: STATUS_KEYS_BY_TOKEN[status])
    }
  }

  scope :upcoming, -> { where(["due_date > ?",Time.zone.now.to_fs(:db)]) }
  scope :overdue, -> { where(["due_date < ?",Time.zone.now.to_fs(:db)]) }

  scope :latest, -> { order(:id) }
  scope :duetoday, -> { where([" itil_tasks.due_date >= ? and itil_tasks.due_date <= ?", Time.zone.now.beginning_of_day, Time.zone.now.end_of_day]) }
  scope :mytasks, lambda { |user| where(owner_id: user.id) }
  # scope :number_of_tasks, lambda { |type| { conditions: [ "status = ?", type ] } }

  scope :my_tasks, lambda { |user| 
    where(["owner_id = ? AND status != ?", user.id, STATUS_KEYS_BY_TOKEN[:completed]])
    .order("due_date ASC")
  }

  scope :overdue_inside, lambda { |start, stop|
    where(["itil_tasks.due_date >= ? and itil_tasks.due_date <= ?", start, stop])
  }
  
  scope :by_group , lambda  { |group_id|
    where(group_id: group_id) unless (group_id.blank? || group_id == CommonConstants::CALENDAR_ALL_GROUPS)
  }

  scope :by_agent , lambda  { |owner_id|
    unless owner_id.blank?
      owner_id.eql?("0") ? where('owner_id IS NULL') : where(owner_id: owner_id)
    end
  }

  scope :by_module , lambda { |module_name|
    where(["itil_tasks.taskable_type in (?)", module_name])
  }

  scope :excluded_tasks, -> { where.not(taskable_type: %w[Project Journey]) }

  scope :autocomplete, lambda { |title|
    where(["title like ?", title])
  }

  # scope :pending_tasks, lambda {|time|
  #       {conditions: [ "notified = 0 AND notify_at is not NULL and due_date <= ? and notify_at <= ?",
  #                           time, time.to_i] }}

  central_publishable central_target: :task, blueprint: Itil::ItTaskBlueprint

  include ::Itil::Activities
  after_commit :activity_on_create, on: :create, if: -> { project_task? }
  after_commit :activity_on_update, on: :update, if: -> { project_task? }
  handle_associations_updated_at parent_entity: :taskable, update_when: proc { taskable&.is_a?(Itil::Problem) }

  COUNT_INDEXED_FIELDS = [:workspace_id, :account_id, :deleted, :due_date, :group_id, :owner_id, :taskable_id, :taskable_type, :status, :user_id]

  NOTIFY_TIME = [
    [:never, "Never", 0, 'never'],
    [:fifteen, "15 Minutes", 900, 'fifteenminutes'],
    [:thirty, "30 Minutes", 1800, 'thirtyminutes'],
    [:fortyfive, "45 Minutes", 2700, 'fortyfiveminutes'],
    [:onehour, "1 Hour", 3600, 'onehour'],
    [:twohour, "2 Hours", 7200, 'two']
  ]

  NOTIFY_TIME_OPTIONS = NOTIFY_TIME.map { |i| [i[1], i[2]] }
  NOTIFY_TIME_OPTIONS_FOR_SELECT = NOTIFY_TIME.map { |i| [i[2], i[1]] }
  NOTIFY_TIME_KEY = Hash[*NOTIFY_TIME.map { |i| [i[2], i[3]] }.flatten]
  NOTIFY_TIME_KEY_BY_TOKEN = Hash[*NOTIFY_TIME.map { |i| [i[0], i[2]] }.flatten]
  NOTIFY_TIME_TOKEN_BY_KEYS = Hash[*NOTIFY_TIME.map { |i| [i[2], i[0]] }.flatten]
  NOTIFY_NAMES_BY_KEY = Hash[*NOTIFY_TIME.map { |i| [i[2], i[1]] }.flatten]

 STATUSES = [
    [:open, "Open", 1, 'open'],
    [:inprogress, "In Progress", 2, 'inprogress'],
    [:completed, "Completed", 3, 'completed'],
    [:blocked, 'Blocked', 4, 'blocked']
  ]

  STATUS_OPTIONS = STATUSES.map { |i| [i[1], i[2]] }
  STATUS_OPTIONS_FOR_SELECT = STATUSES.map { |i| [i[2], i[1]] }
  STATUS_NAMES_BY_KEY = Hash[*STATUSES.map { |i| [i[2], i[3]] }.flatten]
  STATUS_TOKEN_BY_KEYS = Hash[*STATUSES.map { |i| [i[2], i[0]] }.flatten]
  STATUS_KEYS_BY_TOKEN = Hash[*STATUSES.map { |i| [i[0], i[2]] }.flatten]
  STATUS_ID_WITH_KEY = Hash[*STATUSES.map { |i| [i[2], i[3]] }.flatten]
  STATUS_TOKEN_BY_NAME = Hash[*STATUSES.map { |i| [i[1], i[0]] }.flatten]
  RESOLVED_STATUSES = [STATUS_KEYS_BY_TOKEN[:completed]]
  STATUS_CATEGORY_MAPPING = { STATUS_KEYS_BY_TOKEN[:open] => :open, STATUS_KEYS_BY_TOKEN[:completed] => :done }

  GOOGLE_CALENDAR_APP_NAME = 'google_calendar'

TASK_FILTERS = [:mytasks, :myticketstasks, :mygrouptasks, :alltickettasks, :allchangetasks, :allarchivedticketstasks]

  TASK_DUE_BY = [
    [ :over_due,         'over_due',       1 ], 
    [ :due_today,       'due_today',       2 ], 
    [ :upcoming,        'upcoming',        3 ], 
    [ :complete,        'complete',        4 ]
  ]  
  
  TASK_DUE_BY_TYPES_KEYS_BY_TOKEN = Hash[TASK_DUE_BY.map { |i| [i[0], i[2]] }]

  MAX_TITLE_LEN = 255

  TASK_TABS = [
      {:key => 'duetoday', :name => "project_tasks.dashboard.tabs.due_today" },
      {:key => 'overdue', :name => "project_tasks.dashboard.tabs.overdue" },
      {:key => 'upcoming', :name => "project_tasks.dashboard.tabs.upcoming" },
      {:key => 'completed', :name => "project_tasks.dashboard.tabs.completed" },
  ]

  ["open?","inprogress?","completed?"].each do |meth|
    eval %(
      def #{meth}
        status == STATUS_KEYS_BY_TOKEN["#{meth.chop}".to_sym]
      end
    )
  end

  def _bb_extras
    ",p=#{taskable_id}"
  end

  def form_due_date
    unless @due_by_date.blank?
      @due_by_time = @due_by_time.blank? ? Time.end_of_workday(DateTime.parse("#{@due_by_date}")).strftime(
      "%I:%M%p") : @due_by_time
      self.due_date = parse_date(@due_by_date,@due_by_time)
    end
  end

  def save(...)
    process_save {
      self.task_state ||= Itil::ItTaskStates.new if task_state.blank?
      super(...)
    }
  end

  def set_closed_at
    time = completed? ? Time.zone.now : nil
    self.closed_at = time
    task_state&.closed_at = time
  end

  def set_action_epoch
    self.modified_action_epoch_time = Time.now.utc
  end

  def set_ola_timer_stopped_at
    return unless status_changed?
    if state_active?(status)
      task_state.ola_timer_stopped_at = nil
    else
      task_state.ola_timer_stopped_at ||= Time.zone.now
    end
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def workspace_name
    workspace.try(:name)
  end

  class << self
    def search_migration_enabled?
      MemoizeUntil.min(:task_search_migration) { BaseRedis.key_exists?(Redis::RedisKeys::TASK_SEARCH_MIGRATION) }
    end

    def find_deleted(id)
      with_exclusive_scope {
        find_by(id: id)
      }
    end

    def permissible_taskable_types(current_account = Account.current)
      permissible_modules = ["Helpdesk::Ticket"]
      modules_by_feature = {:itil_modules => CommonConstants::ITIL_TASKABLE_TYPE, :project => ["Project"]}
      modules_by_feature.each {|mod, feat| permissible_modules += feat if current_account.features_included?(mod) }
      permissible_modules
    end

    def notify_time_options
      NOTIFY_TIME.map { |i| [ I18n.t(i[3]), i[2] ] }
    end

    def status_options
      STATUSES.map { |i| [I18n.t(i[3]), i[2]] }
    end

    def translate_value(value)
      STATUS_ID_WITH_KEY.value?(value) ? I18n.t(value) : CustomTranslate.label(value)
    end
  end

  def human_display_id
    "TSK-#{display_id}"
  end

  def archived_ticket?
    taskable.archive_ticket?
  end

  def to_param
    display_id ? display_id.to_s : nil
  end

  def agent_assigned?
    model_changes.key?(:owner_id) && self.owner_id
  end

  def notify_agent_enabled?(notification_type)
    e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
    e_notification.agent_notification?
  end

  def to_liquid
    @itil_task_drop ||= Itil::TaskDrop.new self
  end
  
  def url_protocol
    account.url_protocol
  end

  def status_name
    STATUS_NAMES_BY_KEY[status] || Task::Status.fetch_statuses(taskable_type.demodulize.downcase)[status].value
  end

  def translated_status_name
    value = status_name
    STATUS_NAMES_BY_KEY.key?(status) ? I18n.t(value) : CustomTranslate.label(value)
  end

  def status_details
    Task::Status.fetch_statuses(taskable_type.demodulize.downcase)[status]
  end

  def notify_time
    NOTIFY_NAMES_BY_KEY[self.notify_before]
  end

  def translated_notify_time
    I18n.t(NOTIFY_TIME_KEY[self.notify_before])
  end
  
  def due_date_display
    date_in_account_format(due_date)
  end

  def status_hash
    {id: status, name: status_name}
  end

  def api_status_hash
    { id: status, name: translated_status_name }
  end

  def ola_paused?
    !completed? && !state_active?(status)
  end

  def owner_info
    owner ? { id: owner.id, name: owner.name } : {}
  end

  def entity_type_for_search
    ITIL_TASK_ENTITY_TYPE
  end

  def description_text
    return "" if description.blank?
    html_to_plain_text(description)
  end

  def state
    task_state.id if task_state.present?
  end

  def resolved
    completed?
  end

  def as_json(options = {})
    return super options if options[:tailored_json]
    module_id = "#{self.taskable_type.demodulize.downcase}_id"
    options[:methods] = [:notify_time]
    options[:except] = [:account_id, :taskable_id, :notify_before, :taskable_display_id, :dependencies_count, :parent_id, :root_id, :start_date]
    options[:except].delete(:start_date) if taskable_type.to_sym == :Project #task reminder notification
    json_hsh = super options
    json_hsh['it_task'][:custom_field] = custom_fields if custom_fields?
    json_hsh["it_task"][module_id] = taskable_display_id
    json_hsh["it_task"]["description"] = Helpdesk::HtmlSanitizer.plain(description || '').strip # task desc being a desc_html field, sanitising for API
    json_hsh["it_task"]["description_html"] = self.description
    json_hsh
  end

  def to_search_count_es_json
    to_json(root: false, tailored_json: true, only: COUNT_INDEXED_FIELDS)
  end
  
  def count_fields_updated?
    (@model_changes.try(:keys) & COUNT_INDEXED_FIELDS).try(:any?) 
  end
  
  #Used By Mobile
  def taskable_human_display_id
    taskable.human_display_id
  end

  def taskable_status
    taskable.status
  end
  #Used By Mobile#Ends

  def system_changes= args
    @actor ||= Enrichment::Actor.new({
      type: args[:automation][:type],
      id: 0,
      name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
    })
    @central_changes ||= {}
    @central_changes[:system_changes] ||= []
    @central_changes[:system_changes].push(args[:rule])
  end

  def parse_model_changes(_changes)
    if _changes.has_key?(:owner_id)
      _changes[:owner_name] = [DONT_CARE_VALUE, _changes[:owner_name]]
    end
    if _changes.has_key?(:group_id)
      _changes[:group_name] = [DONT_CARE_VALUE, _changes[:group_name]]
    end
    if _changes.has_key?(:status)
      _changes[:status_name] = [DONT_CARE_VALUE, _changes[:status_name]]
    end
    if _changes.has_key?(:description)
      _changes[:description] = [DONT_CARE_VALUE, MODIFIED_FIELD]
    end
    if _changes.key?(:ola_policy_id)
      _changes[:ola_policy] = { id: _changes.delete(:ola_policy_id), name: _changes.delete(:ola_policy_name), ola_workspace_id: _changes.delete(:ola_workspace_id) }
      _changes[:ola_policy].merge!( { bh_id: _changes.delete(:business_calendar_id), bh_name: _changes.delete(:business_calendar_name), bh_workspace_id: _changes.delete(:business_calendar_workspace_id) } ) if _changes.key?(:business_calendar_id)
    end
    _changes[:planned_start_date] = [DONT_CARE_VALUE, (_changes[:planned_start_date].last || NONE)] if _changes.key?(:planned_start_date)
    _changes[:planned_end_date] = [DONT_CARE_VALUE, (_changes[:planned_end_date].last || NONE)] if _changes.key?(:planned_end_date)
    _changes[:planned_effort] = [DONT_CARE_VALUE, (_changes[:planned_effort].last || NONE)] if _changes.key?(:planned_effort)
    _changes[:workspace_name] = [DONT_CARE_VALUE, workspace.name] if _changes.key?(:workspace_name)
    _changes
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # constructing associations hash for destroyed_by_association action will throw exception in many places due to association record deletion
    # to handle this, added the !destroyed_by_association check and rescue association blueprint action
    if deleted? || (destroyed? && !destroyed_by_association)
      params.merge!(associations: blueprint.render_as_hash(self, view: :central_associations)) rescue params
    end
    params[:central_properties].merge!("problem_activities_flag":  Account.current.problem_activities_to_central? ? true : BaseRedis.key_exists?('problem_activity_' + Account.current.id.to_s) ? true : false)
    update_central_properties_polymorphic_key(params) if destroyed? && taskable_type == Archival::ArchivalConstants::ARCHIVAL_MAPPING_CLASS
    params
  end

  def group_agents
    if self.group_id
      agent_list = self.group.assignable_agent_groups.map{|agent_group| [agent_group.user.name_with_suffix,agent_group.user_id]}
      agent_list << [self.owner.deactivated_name, self.owner_id] if self.owner&.deactivated_agent?
      return agent_list
    elsif Workspace.multi_workspace_mode? && workspace_id
      agent_list = workspace.agents_from_cache.map { |agent| [agent.user.name_with_suffix, agent.user_id] }
      agent_list << [owner.deactivated_name, owner_id] if owner&.deactivated_agent?
      return agent_list
    end
    agent_list = self.account.agents_from_cache.map{ |agent| [agent.user.name_with_suffix, agent.user.id] }
    agent_list << [self.owner.deactivated_name, self.owner_id] if self.owner&.deactivated_agent?
    agent_list
  end

  def subject_or_description
    [title, description]
  end

  def workflow_owner
    Va::Config::TASK_WORKFLOW
  end

  def group_name
    group ? group.name : 'none'
  end

  def responder_name
    owner.nil? ? 'No Agent' : owner.name
  end

  def set_flexifield_form_id
    flexifield.form_id = @custom_form.id if custom_fields?
  end

  def custom_form
    @custom_form ||= if journey_task?
      task_form || TaskForm.new
    else
      custom_fields? ? account.safe_send(service_form_name) : Itil::ItTaskForm.new
    end
  end

  def custom_field_aliases
    @custom_field_aliases ||= begin
      custom_form.custom_fields.map(&:name)
    end
  end

  def custom_field_name_to_field
    @custom_field_name_to_field ||= begin
      custom_form.custom_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field }
    end
  end

  # Overridden methods for TPCR module Tasks
  def custom_field
    return unless custom_fields?
    super
  end
  alias_method :custom_fields, :custom_field

  # Skip the formserv gem's before_create/before_update formula computation.
  # Task formula computation is handled at the controller level via
  # FormService::Formula::FieldHandler.call in compute_task_formula_values.
  def compute_formula_fields(_is_update); end

  # Intercept formula field values from custom_field params before they reach the
  # flexifield layer (formula columns don't exist in flexifield tables).
  # Stores formula values in itil_task_additional_data.formulas JSON instead.
  # Iterates fields once by type — aligned with RTE branch pattern for clean merge.
  def custom_field=(custom_field_hash)
    return if custom_field_hash.blank?

    form = custom_form
    return if form.blank?

    build_itil_task_additional_data(account_id: account_id) if task_formula_fields_enabled? && !itil_task_additional_data

    additional_value_field_names = []
    form.custom_fields.each do |field|
      next unless field.formula_field?

      additional_value_field_names << field.name.to_s
      next unless custom_field_hash.key?(field.name) || custom_field_hash.key?(field.name.to_s)

      store_formula_field_value(formula_storage_model, field, custom_field_hash[field.name])
    end

    custom_field_hash = custom_field_hash.except(*additional_value_field_names)
    super(custom_field_hash)
  end

  [0, 1].each do |idx|
    define_method "flexifield_#{idx}" do
      return unless custom_fields?
      if super().nil?
        send("build_flexifield_#{idx}")
        super().send("#{self.class::FORM_ID}=", custom_form.id) unless custom_form.nil?
        super().account_id = account_id
      end
      super().send("#{self.class.name.demodulize.underscore}=", self) unless destroyed?
      super()
    end
  end
  alias_method :flexifield, :flexifield_0

  def custom_fields?
    return !(transaction_include_any_action?([:create]) || new_record?) if journey_task?

    @custom_fields_present ||= %w(ticket problem change release).include?(taskable_type_mod)
    @custom_fields_present
  end

  def render_stack_rank?
    taskable_type_mod.to_sym.in?(%i(ticket problem change release))
  end

  def custom_field_hash_v2(fetch_lookups = false)
    return unless custom_fields?
    custom_form.custom_fields.each_with_object([]) do |field, arr|
      value = field.formula_field? ? get_formula_value(formula_storage_model, field) : compute_field_values(field, custom_field[field.name], fetch_lookups)
      arr.push({
        name: field.name,
        column: field.column_name,
        label: field.label,
        value: value,
        type: task_field_type(field)
      })
    end
  end

  def task_field_type(field)
    type = journey_task? ? field.service_field_type.to_sym : field.field_type
    type.to_s.delete_prefix('custom_')
  end

  def custom_field_simple_hash
    return unless custom_fields?
    custom_form.custom_fields.each do |field|
      if field.formula_field?
        custom_field[field.name] = get_formula_value(formula_storage_model, field)
      else
        fetch_lookups = field.lookup_field? || field.multi_lookup_field? || field.attachment_field?
        custom_field[field.name] = compute_field_values(field, custom_field[field.name], fetch_lookups, true)
      end
    end
    custom_field
  end

  def compute_field_values(custom_field, data, fetch_lookups, simple_hash = false)
    return if data.blank?

    return data&.to_date if custom_field.date_only?

    return data unless fetch_lookups

    handle_by_field_type(custom_field, data, simple_hash)
  end

  def handle_by_field_type(custom_field, data, simple_hash)
    case custom_field.type
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_radio]
      { id: data.to_i, value: custom_field.choices_id_to_value[data.to_i] }
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
      data.map { |val| { id: val.to_i, value: custom_field.choices_id_to_value[val.to_i] } }
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
      return extract_lookup_value(custom_field, data) if simple_hash
      { id: custom_field.field_options[:data_source], value: data }
    when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      fetch_attachments(self)
    else
      data
    end
  end

  def task_formula_fields_enabled?
    Account.current.itsm_task_new_field_types? && Account.current.features_included?(:formula_attachment_fields)
  end

  def extract_lookup_value(field, data)
    values = field.bo_lookup? ? bo_source_values(field.bo_id, data) : LookupFields::ViewHandler.get_datasource_value(field.data_source, data)
    values.is_a?(Array) ? values.map { |v| {id: v[0], value: v[1]} } : { id: data, value: values }
  end

  def custom_fields
    cf_hash = custom_field.each_with_object({}) { |(k, v), hash| hash[k[3..-1]] = v }
    custom_form.custom_fields.each do |field|
      next unless field.formula_field?

      cf_hash[field.name[3..-1]] = get_formula_value(formula_storage_model, field)
    end
    cf_hash
  end

  def field_data
    custom_field_hash_v2.map(&:stringify_keys)
  end

  def can_associate_attachments?
    Account.current.itil_attachments.standalone.where(id: collect_attachment_ids(field_data)).present?
  end

  def collect_attachment_ids(fields)
    fields.filter_map { |field| field['value'] if attachment?(field['type']) }.flatten.compact.uniq
  end

  def task_custom_activity
    custom_form.custom_fields.each_with_object({}) do |field, hsh|
      field_value = safe_send(field.name)
      if field_value.present?
        hsh[field.label] = [field.dropdown? ? field.choices_id_to_value[field_value] :
            ([:custom_text, :custom_paragraph, :custom_url].include?(field.field_type) ? MODIFIED_FIELD : field_value)]
      end
    end
  end

  def added_to_google_calendar?
    integrated_resources.each do |resource|
      return true if resource.application_name.eql?(GOOGLE_CALENDAR_APP_NAME)
    end
    false
  end

  def taskable_type_mod_key_for_ola
    OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP[taskable_type_mod]
  end

  def update_ola_escalation_values(isescalated, escalation_level)
    self.isescalated = isescalated if isescalated.present?
    self.escalation_level = escalation_level
    save
  end

  def manual_ola=(value)
    self.task_state ||= Itil::ItTaskStates.new
    self.task_state.manual_ola = value
  end

  def ola_enabled?
    Account.current.ola_policy_enabled?(taskable_type_mod)
  end

  def due_date_getting_changed_overriding_ola?(unknown_time_zone_due_date_string_from_request)
    return false if unknown_time_zone_due_date_string_from_request.blank?
    return true if due_date.nil?
    utc_time_zone_due_datetime_from_request = Time.zone.parse(unknown_time_zone_due_date_string_from_request)
    utc_time_zone_due_datetime_from_db = due_date
    (utc_time_zone_due_datetime_from_request - utc_time_zone_due_datetime_from_db).abs > 60 # ignoring 60 seconds precision
  end

  def ola_policy_detail
    ola_policy.ola_details.first
  end

  def set_ola_policy(force_set_ola = false)
    self.task_state ||= Itil::ItTaskStates.new
    return if condition_out_of_favour_for_set_ola(force_set_ola)
    default_ola_policy = default_ola
    return unless default_ola_policy.present? && default_ola_policy.active

    unless account.features_included?(:customer_olas)
      self.ola_policy ||= default_ola_policy
      return
    end
    self.ola_policy = (matched_custom_ola_policy || default_ola_policy)
  end

  def update_resolution_time_by_bhrs
    self.task_state ||= Itil::ItTaskStates.new
    BusinessCalendar.execute(get_past_group_if_any, self) do
      task_state.resolution_time_updated_at = Time.zone.now
      args = []
      if ola_policy_id.blank? && task_state.resolution_time_updated_at_was.blank?
        args << created_at
        args << (closed_at.presence || task_state.resolution_time_updated_at)
      else
        args.concat([task_state.resolution_time_updated_at_was, task_state.resolution_time_updated_at])
      end
      # resolution_time_by_bhrs will be updated when status is changed from OLA timer ON to (ON/OFF)
      # for older completed tasks ola_timer_stopped_at value will be nil. Hence adding the closed_at check here
      change_resolution_time_by_bhrs(*args) if !new_record? && (ola_timer_stopped_at.nil? && closed_at_was.nil?)
    end
  end

  def set_ola_violation_flag(**options)
    begin
      task_state.ola_violated = ola_violated?

      return unless task_state.ola_violated_changed?

      ola_violated = task_state.changes[:ola_violated][1]
      task_state.update_columns(ola_violated: task_state.ola_violated) if options[:sneaky_save]

      if ola_violated
        @model_changes ||= {}
        @model_changes[:ola_violated] = task_state.ola_violated
        trigger_system_workflow_event(**options) if options[:manual_workflow_trigger]
      end
    rescue => e
      Rails.logger.info("Error in setting SLA violation flag for ItTask ID: #{id} - #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def ola_violated?
    due_by.present? && ((task_state.closed_at || Time.zone.now) > due_by)
  end

  def update_dueby
    BusinessCalendar.execute(group, self) do
      created_time = created_at || Time.zone.now
      total_time_worked = resolution_time_by_bhrs.to_i
      business_calendar_config = Group.default_business_calendar(group)
      self.due_date = ola_policy_detail.calculate_due_by(created_time, total_time_worked, business_calendar_config)
    end
  end

  def workspace
    Workspace.current_workspace(try(:workspace_id))
  end

  def calendar_sync_integration_enabled?(installed_app)
    installed_app.configs_allow_task
  end

  def fetch_deleted_object(options)
    return self.class.where(id: options[:central_properties][:id]).rewhere(deleted: true).first
  end

  def trigger_create_callbacks(options = {})
    notify_task_agent if agent_assigned? && !!options[:zendesk_import].eql?(false)
    notify_task_group if group_assigned?
    send_reminder_mail_on_create if notify_before != 0 && !!options[:zendesk_import].eql?(false) && (manual_ola || state_active?(status))
    create_calendar_event if agent_assigned?
    activity_on_create
  end

  def trigger_update_callbacks(_options = {})
    if deleted
      delete_calendar_event
      Itil::Notifier.send(:send_journey_notification, Itil::EmailNotification::JRN_TASK_STATUS_CHANGED, self) if journey_task?
    else
      notification_for_task_modification unless via_ws_migration_tool?
      update_calendar_event
    end
    activity_on_update unless via_ws_migration_tool?
    check_for_reminder
  end

  def set_base_values(options = {})
    set_default_values
    form_due_date
    set_taskable_display_id
    set_closed_at if status_changed?
    set_action_epoch
    remove_invalid_owner_id unless skip_owner_id_nullification?(options)
    check_deactivated_agent?
    set_ola_policy if set_ola_policy?(options[:action])
    self.addtogoogle = options[:add_to_google].nil? ? added_to_google_calendar? : options[:add_to_google]
    self.user_id ||= User.current&.id
    unset_business_agent if check_ba_restrict?
  end

  def enqueue_callbacks_worker
    SidekiqWorker.enqueue(Task::TriggerCallbacksWorker, {task_id: id, model_changes: model_changes, current_action: central_v2_operation, zendesk_import: !!zendesk_import?, add_to_google: !!addtogoogle, current_user: User.current&.id})
  end

  def journey_task?
    taskable_type.eql?('Journey')
  end

  def journey
    return unless journey_task?

    @journey ||= begin
      user.make_current if User.current.blank? && user.present?

      taskable.is_a?(Journey) ? taskable : fetch_journey
    end
  end

  def fetch_journey
    ::Journeys::ApiHelper.fetch_journey_requests(taskable_id.to_s, false)&.first
  end

  def journey_request_owner
    return unless journey_task?

    journey.try(:owner)
  end

  def journey_cancelled_or_deleted?
    return false unless journey_task?

    journey_status = journey&.status.to_s.downcase
    %w[cancelled deleted cancellation_in_progress deletion_in_progress].include?(journey_status)
  end

  # After a reminder fires, Kairos reschedules the next run. Stop chaining when the journey or task
  # is no longer active (one final reminder may still be sent on that last scheduled run).
  def schedule_next_journey_task_reminder?
    return false if completed? || deleted?
    return false if journey_cancelled_or_deleted?

    true
  end

  def additional_data=(data)
    self.itil_task_additional_data ||= build_itil_task_additional_data(account_id: account_id)
    # Merge new data with existing data to preserve tracking and other keys
    existing_data = self.itil_task_additional_data.additional_data || {}
    self.itil_task_additional_data.additional_data = existing_data.deep_merge(data || {})
  end

  def additional_data
    itil_task_additional_data&.additional_data
  end

  # Returns the storage model for formula field values.
  # Builds itil_task_additional_data on first access if absent — use only in write paths.
  # Read paths should use itil_task_additional_data directly (nil-safe via get_formula_value's &. navigation).
  def formula_storage_model
    @formula_storage_model ||= itil_task_additional_data
  end

  def task_type
    task_form&.service_form_id.present? ? TaskForm::FORM_TASK : TaskForm::PLAIN_TASK
  end

  def unassigned_notification
    publish_to_central(TASK_UNASSIGNED_NOTIFICATION_PAYLOAD_TYPE)
  end

  def reminder_notification
    publish_to_central(TASK_REMINDER_NOTIFICATION_PAYLOAD_TYPE)
  end

  def publish_to_central(payload_type)
    central_prop = { payload_type: payload_type }
    central_properties = collect_properties_v2(central_prop)
    push_to_central_v2(central_properties)
  end

  def push_archived_central_payload
    publish_to_central('task_sync')
  end

  private

  def get_dropdown_choices
    @dropdown_choices_hash ||= custom_form.custom_dropdown_fields.each_with_object({}) do |field, ch_hash|
      ch_hash[field.name] = field.choices.each_with_object({}) { |ch, h| h[ch.id] = ch.value }
    end
  end

  def check_for_reminder
    if deleted? || !state_active?(status) || notify_before == 0
      remove_remainder_mail
    elsif (model_changes.include?(:status) && !state_active?(model_changes[:status][0])) || (model_changes.key?(:notify_before) || model_changes.key?(:due_date))
      send_reminder_mail
    end
  end

  def check_ticket_task_type
    self.taskable_type.eql?('Helpdesk::Ticket')
  end
  
  def unset_business_agent
    return if journey_task?
    return if workspace&.business_workspace? && check_ticket_task_type
    self.owner_id = nil if responder&.business_agent?
  end

  def agent_or_group_changed?
    group_id_changed? || (owner_id_changed? && owner_id.present?)
  end

  def check_ba_restrict?
    (workspace_id_changed? || agent_or_group_changed?) && owner_id.present?
  end

  def skip_owner_id_nullification?(options)
    options[:request_type].eql?(:v2_api) && options[:private_api?].eql?(false) && (owner_id_changed? || group_id_changed?)
  end

  def store_model_changes
    @model_changes ||= {}
    # used to capture changes done as part of task automator execution
    if Thread.current[:"va_action_#{id}_#{Account.current.id}"]
      @task_changes_for_workflow = {}
      @task_changes_for_workflow.merge!(changes.to_hash)
    end
    @model_changes.merge!(flexifield.changes.symbolize_keys).merge!({ flexifield_changes: flexifield.changes.symbolize_keys }) if flexifield&.changed?
    @model_changes.merge!( { flexifield_1_changes: flexifield_1.changes.symbolize_keys } ) if flexifield_1&.changed?
  end

  def collect_model_changes
    @collected_model_changes ||= (
      begin
        super()

        if taskable_type.eql?('Helpdesk::Ticket') && @actor && AUTOMATION_NAME_BY_TYPES.include?(@actor.type)
          @central_changes[:misc_changes] ||= {}
          @central_changes[:misc_changes][:system_user_id] = Account.current.system_user_from_cache.id
        end

        if @central_changes.has_key?(:owner_id)
          @central_changes[:owner_name] = self.owner.nil? ? NONE : self.owner.name
        end

        if @central_changes.has_key?(:group_id) && !self.group.nil?
          @central_changes[:group_name] = self.group.name
        end

        if @central_changes.has_key?(:status)
          @central_changes[:status_name] = self.status_name
        end
        collect_custom_field_changes if custom_fields? && (@model_changes.key?(:flexifield_changes) || @model_changes.key?(:flexifield_1_changes))
        collect_formula_field_changes
        human_readable_planned_effort_in_model_changes

        @central_changes[:workspace_id] = [nil, workspace_id] if !@central_changes.key?(:workspace_id) && transaction_include_any_action?([:create])
        @central_changes[:workspace_name] = workspace.name if @central_changes.key?(:workspace_id) && workspace.present?
      rescue => e
          Rails.logger.info("Error occurred in task collected_model_changes - #{e.inspect} - #{e.backtrace}")
          NewRelic::Agent.notice_error(e)
          @central_changes = nil
      end
      # to set `@collected_model_changes`
      # to make sure collect_model_changes executes only once
      true
    )
  end

  def collect_custom_field_changes
    @central_changes[:custom_fields] = []
    custom_field_changes = @central_changes.delete(:flexifield_changes)&.except(:account_id, :it_task_form_id)
    custom_field_changes.each do |field_name, field_values|
      field = custom_field_name_to_field[field_name.to_s]
      next if field.nil?
      if field.field_type == :custom_dropdown
        value = field.choices_id_to_value[field_values.last]
      else
        value = field_values.last
      end
      value ||= Enrichment::Constant::NONE
      changes = [Enrichment::Constant::DONT_CARE_VALUE, value]
      @central_changes[:custom_fields].push({ name: field.label, value: changes, field_name: field.name })
      @task_changes_for_workflow[field.name] = changes if Thread.current[:"va_action_#{id}_#{Account.current.id}"]
    end
    custom_field_blob_changes = @central_changes.delete(:flexifield_1_changes)
    return unless custom_field_blob_changes.present? && custom_field_blob_changes[:blob].present?
    previous_blob = custom_field_blob_changes[:blob].first ? custom_field_blob_changes[:blob].first : {}
    previous_blob = JSON.parse(previous_blob) if previous_blob.is_a?(String)
    current_blob = custom_field_blob_changes[:blob].last
    current_blob.each do |text_field_name, value|
      if (previous_blob[text_field_name].present? || value.present?) && !value.eql?(previous_blob[text_field_name]) && custom_field_name_to_field[text_field_name]
        val = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
        val = [previous_blob[text_field_name], value] if journey_task?
        @central_changes[:custom_fields].push({name: custom_field_name_to_field[text_field_name].label, value: val, field_name: custom_field_name_to_field[text_field_name].name})
        @model_changes[text_field_name.to_sym] = [previous_blob[text_field_name], current_blob[text_field_name]]
        task_field_name = custom_field_name_to_field[text_field_name].name
        @task_changes_for_workflow[task_field_name] = @model_changes[text_field_name.to_sym] if Thread.current[:"va_action_#{id}_#{Account.current.id}"]
      end
    end
  end

  def set_default_values
    @due_by_date ||= default_due_date if due_date.blank?

    self.notify_before ||= 0
    self.status ||= STATUS_KEYS_BY_TOKEN[:open]
    taskable.status = taskable_ticket_status if taskable_ticket_status
  end

  def agent_group_validation_for_api
    if group_id_changed? || owner_id_changed?
      if self.owner_id && self.group_id
        group = workspace.groups_from_cache.detect { |grp| grp.id == group_id.to_i }
        self.errors.add(:agent_group, "Invalid agent-group combination") if group.blank? || group.agent_groups.where(user_id: self.owner_id).blank?
      else
        self.errors.add(:group_id, "Group not found for given group_id") if self.group_id.present? && account.groups_from_cache.detect { |grp| grp.id == self.group_id.to_i }.blank?
        self.errors.add(:owner_id, "Agent not found for given user_id") if self.owner_id.present? && account.agents_from_cache.detect { |a| a.user_id == self.owner_id.to_i }.blank?
      end
    end
  end  

  def valid_task_statuses?
    # skip status validation only when properties of task(mapped to deleted status) is updated through workflow
    taskable_mod = taskable_type.demodulize.downcase
    valid_statuses = Thread.current[:"va_action_#{id}_#{Account.current.id}"] ? Task::Status.fetch_status_ids(taskable_mod) : Task::Status.fetch_active_status_ids(taskable_mod)
    errors.add('', I18n.t("itil.task.errors.deleted_status")) unless valid_statuses.include?(status)
  end

  def project_task? #check included to prevent activities & notification during Project data seed
    self.taskable_type.eql?("Project")   
  end
    
  def generate_activity_hash
    return {} if project_task? || !taskable
    {
      :initial => create_task_activities('itil.activities.task.new_task.long','itil.activities.task.new_task.short',{'eval_args' => task_url }),
      :status => create_task_activities('itil.activities.task.status_change.long','itil.activities.task.status_change.short',{'status_name' => status_name,'eval_args' => task_url}),
      :owner_id =>create_task_activities((owner ? ((model_changes[:owner_id] && model_changes[:owner_id][0].nil?) ? 'itil.activities.task.assigned.long' :
                  'itil.activities.task.reassigned.long') : 'itil.activities.task.assigned_to_nobody.long'),(owner ? 'itil.activities.task.assigned.short' :
                   'itil.activities.task.assigned_to_nobody.short'),(owner ? {'eval_args' => {'responder_path' => ['responder_path',
                  {'id' => owner.id, 'name' => owner.name}],"itil_comment_path" => task_url["itil_comment_path"]}} : {'eval_args' => task_url})),
      :due_date =>create_task_activities('itil.activities.task.due_date_change.long','itil.activities.task.due_date_change.short',
                  {'due_date' => due_date_display,'eval_args' =>task_url}),
      :deleted => create_task_activities((deleted ? 'itil.activities.task.deleted.long' : 'itil.activities.task.restored.short'),
                  (deleted ? 'itil.activities.task.deleted.short' : 'itil.activities.task.restored.short'), {'eval_args' => task_url}),
      planned_start_date: create_task_activities('itil.activities.task.planned_start_date_change.long', 'itil.activities.task.planned_start_date_change.short', { 'planned_start_date' => date_in_account_format(planned_start_date), 'eval_args' => task_url }),
      planned_end_date: create_task_activities('itil.activities.task.planned_end_date_change.long', 'itil.activities.task.planned_end_date_change.short', { 'planned_end_date' => date_in_account_format(planned_end_date), 'eval_args' => task_url }),
      planned_effort: create_task_activities((planned_effort ? 'itil.activities.task.planned_effort_change.long' : 'itil.activities.task.planned_effort_change.long_none'), (planned_effort ? 'itil.activities.task.planned_effort_change.short' : 'itil.activities.task.planned_effort_change.short_none'), { 'planned_effort' => planned_effort, 'eval_args' => task_url }),
      group_id: create_task_activities('itil.activities.task.group_change.long', 'itil.activities.task.group_change.short', {'group_name' => group_name, 'eval_args' => task_url})
    }
  end

  def remove_remainder_mail
    args = {method: "deque_job".freeze, id: id, partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'task_remainders'}}
    SidekiqWorker.enqueue(Scheduler::KairosScheduler,args)
  end

  def notify_task_agent
    return if project_task? || owner_id.nil?

    owner_id_assigned_notification
  end
 
  def notify_task_group
    notification_type = Itil::EmailNotification::TASK_ASSIGNED_TO_GROUP
    Itil::Notifier.send_with_sidekiq(:notify_module_assigned_to_group, notification_type, self) if group_id && notify_agent_enabled?(notification_type)
  end

  def send_reminder_mail
   args = {method: "enque_job".freeze, id: id, scheduled_time: due_date.ago(self.notify_before).iso8601 , partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id, to_invoke: 'task_remainders'}}
   SidekiqWorker.enqueue(Scheduler::KairosScheduler,args)
  end
     
  alias_method :send_reminder_mail_on_create, :send_reminder_mail

  def notification_for_task_modification
    common_task_modification_notifications
    return if journey_task?

    Itil::Notifier.send_with_sidekiq(:notify_module_assigned_to_group, Itil::EmailNotification::TASK_ASSIGNED_TO_GROUP, self) if group_assigned? && notify_agent_enabled?(Itil::EmailNotification::TASK_ASSIGNED_TO_GROUP)

    Itil::Notifier.send_with_sidekiq(:notification_for_task_modification, Itil::EmailNotification::TASK_RESCHEDULED, self) if model_changes.key?(:due_date) &&
                                                         notify_agent_enabled?(Itil::EmailNotification::TASK_RESCHEDULED)

  end

  def common_task_modification_notifications
    owner_id_assigned_notification
    owner_id_reassigned_notification
    send_task_status_notification
  end

  def owner_id_reassigned_notification
    return unless model_changes.key?(:owner_id) && model_changes[:owner_id][0].present?

    if journey_task?
      prev_owner = Account.current.all_users_including_guest.find_by(id: model_changes[:owner_id][0])
      return if prev_owner.blank?

      prev_owner_email = prev_owner.guest_user? ? prev_owner.jrny_guest_user_info[:email] : prev_owner.email
      Itil::Notifier.send_with_sidekiq(:send_journey_notification, Itil::EmailNotification::JRN_TASK_REASSINED, self, :owner, :agent_notification?, {skip_mod_owner: true, extra_recipients: prev_owner_email})
    else
      Itil::Notifier.send_with_sidekiq(:notification_for_task_modification, Itil::EmailNotification::TASK_REASSIGNED_TO_AGENT, self, {
                                      notify_task_agent: false,
                                      extra_recipients: account.technicians.find_by(id: model_changes[:owner_id][0]).try(:email)
                                    }) if notify_agent_enabled?(Itil::EmailNotification::TASK_REASSIGNED_TO_AGENT)
    end
  end

  def owner_id_assigned_notification
    return unless agent_assigned?

    if journey_task?
      Itil::Notifier.send_with_sidekiq(:send_journey_notification, Itil::EmailNotification::JRN_TASK_ASSINED, self)
    else
      Itil::Notifier.send_with_sidekiq(:notify_module_assigned_to_agent, Itil::EmailNotification::TASK_ASSIGNED_TO_AGENT, self) if notify_agent_enabled?(Itil::EmailNotification::TASK_ASSIGNED_TO_AGENT)
    end
  end

  def handle_task_unassigned_notification

    if owner_id.blank? && status != STATUS_KEYS_BY_TOKEN[:completed]
      task_unassigned_notification = Itil::EmailNotification.find_by(
        notification_type: Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED
      )
      scheduled_time = (updated_at + task_unassigned_notification.options['reminder'].to_i.hours).iso8601
      schedule_job({ id: id, account_id: account_id, to_invoke: 'journey_task_unassigned', scheduled_time: scheduled_time })
    elsif unassigned_to_assigned?
      remove_job({ id: id, account_id: account_id, to_invoke: 'journey_task_unassigned' })
    end
  end

  def handle_task_reminder_notification
    return if model_changes[:owner_id].blank? && model_changes[:status].blank?

    if owner_id.present? && status == STATUS_KEYS_BY_TOKEN[:open]
      # Remove previously scheduled job if task's owner changed from one user to another
      remove_job({ id: id, account_id: account_id, to_invoke: 'journey_task_reminder' }) if previous_owner_present?
      task_reminder_notification = Itil::EmailNotification.find_by(
        notification_type: Itil::EmailNotificationConstants::JRN_TASK_REMINDER
      )
      scheduled_time = (updated_at + task_reminder_notification.options['reminder'].to_i.hours).iso8601
      schedule_job({ id: id, account_id: account_id, to_invoke: 'journey_task_reminder', scheduled_time: scheduled_time })
    elsif status == STATUS_KEYS_BY_TOKEN[:completed]
      remove_job({ id: id, account_id: account_id, to_invoke: 'journey_task_reminder' })
    end
  end

  def previous_owner_present?
    model_changes[:owner_id].present? && model_changes[:owner_id][0].present?
  end

  def send_task_status_notification
    return unless model_changes.key?(:status)

    if journey_task?
      Itil::Notifier.send_with_sidekiq(:send_journey_notification, Itil::EmailNotification::JRN_TASK_STATUS_CHANGED, self)
    else
      notification = completed? ? Itil::EmailNotification::TASK_CLOSED : Itil::EmailNotification::TASK_STATUS_MODIFICATION
      Itil::Notifier.send_with_sidekiq(:notification_for_task_modification, notification,
                                self, { notify_taskable_agent: completed? }) if notify_agent_enabled?(notification)
    end
  end
  
  def group_assigned?
    model_changes.key?(:group_id) && self.group_id
  end

  def unassigned_to_assigned?
    return false unless model_changes.key?(:owner_id)

    model_changes[:owner_id][0].blank? && owner_id.present?
  end

  def task_url
    { "itil_comment_path" => 
      ["itil_comment_path", 
      {'parent_id' => taskable.display_id, 
        'comment_id' => id,
         'parent_type' => taskable_type, 
         'comment_type' => 'task',
         'task_name' => self.title,
         'task_id' => self.human_display_id
      }]
    }
  end

  def create_task_activities(description, short_desc, activity_data)
    {
      :owner => User.current,
      :description => description,
      :short_desc => short_desc,
      :activity_data => activity_data,
      :log_for => taskable
    }
  end
  
  # Only in case of execute scenario call, we are skipping the update_task_count_for_reports method
  # and incrementing the task count to track the number of task created by execute scenario
  # and at the end of execution only once we are updating the total tasks created & publish the report.
  def is_execute_scenario?
    return false if Thread.current[:task_count].nil?
    Thread.current[:task_count] += 1
  end

  def update_task_count_for_reports(action)
    return if is_execute_scenario?
    return unless taskable_type.eql?("Helpdesk::Ticket")
    return if action == "destroy" && !@model_changes.key?(:deleted)
    action = "create" if @model_changes.key?(:deleted) && @model_changes[:deleted][0] == true && @model_changes[:deleted][1] == false
    begin
      return unless taskable && taskable.schema_less_ticket
      taskable.schema_less_ticket.send("update_task_count", action)
      taskable.schema_less_ticket.save
      taskable.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true, :skip_comparison => true})
    rescue => e
      HelpdeskReports::Logger.log("Ticket Reports - task count update err", e)
    end
  end

  def publish_auto_refresh_updates(action)
    return unless taskable_type.eql?("Helpdesk::Ticket")
    return if action == "destroy" && !@model_changes.key?(:deleted)
    begin
      return unless taskable
      taskable.manual_ar_publish("update".freeze, {:manual_publish => true, :task_update => true})
    rescue => e
      Rails.logger.info("Ticket tasks create/destroy AutoRefresh Publish error")
    end

  end

  def set_taskable_display_id
    self.taskable_display_id = taskable.display_id unless taskable_display_id
  end

  def update_google_calendar
    resource = @app.resource
    if model_changes.key?(:status) && self.completed?
      delete_app_event
    elsif addtogoogle && self.owner_id
      if resource
          @app.update 
      elsif !self.completed?  
          @app.create
      end
    else 
      delete_app_event if resource && !addtogoogle && owner_id
    end
  end

  def reload_task
    self.reload if self.display_id.nil?
  end

  # overriding the redis_display_id gem method call as default scope is not handled there
  def get_max_display_id(column)
    self.class.unscoped.where(account_id: self.account_id).maximum(:display_id).to_i + 1
  end

  def push_to_central_v2(params = collect_properties_v2)
    # This check is added to avoid enqueuing jobs to Sidekiq for Project tasks. Since Project is not a valid model in
    # this repo, we get NoMethodError: undefined method `arel_table' for Project:Module, in worker
    return if taskable_type.eql?('Project')
    # when event is triggered via workspace migration tool
    params[:actor_payload].merge!({triggered_from: DataMigrationConstants::CENTRAL_EVENT_SOURCES[:migration_tools]}) if via_ws_migration_tool?
    super(params)
  end

  # Dashboard Filter Addition Starts
  def self.task_filter_data(filter_name,task_filter_id)
      # since  my tasks is the only option, directly assigning value
      condition_hash = [{"condition"=>"owner_id", "operator"=>"is_in", "value"=>0},
                            {"condition"=>"taskable_type", "operator"=>"is_in","value"=> permissible_taskable_types(Account.current).join(",") },
                             {"condition"=>"deleted", "operator"=>"is","value"=> false}]
          
      task_filter_id_val = Dashboard::Constants::TASK_TYPE_VS_NAME[task_filter_id.to_i]
      if [:duetoday,:overdue,:upcoming].include? task_filter_id_val
          condition_hash.push({ "condition" => "due_date", "operator" => "due_by_op", "value" => task_filter_id})
      elsif task_filter_id_val == :completed
          completed = {"condition"=>"status", "operator"=>"is_in","value"=>"#{STATUS_KEYS_BY_TOKEN[:completed]}"}
          condition_hash.push(completed)
      end
      condition_hash
  end

   # def self.find_module_previlege
   #    module_val = ""
   #    permissible_modules = permissible_taskable_types
   #     permissible_modules.each do |modules|
   #       module_val << ("#{modules},")
   #     end
   #     module_val.chop
   #  end
  # Filter Addition Ends

  def task_reopened_now?
    STATUS_KEYS_BY_TOKEN[:completed].eql?(changes.dig(:status,0)) && STATUS_KEYS_BY_TOKEN[:completed]!=self.status
  end

  def matched_custom_ola_policy
    matched_rule_based_ola = nil
    Workspace.ws_execution_rules_order(workspace.ola_policies.non_default.active.where(parent_entity: taskable_type_mod_key_for_ola)).each do |ola_policy|
      if ola_policy.matches? self
        matched_rule_based_ola = ola_policy
        break
      end
    end
    matched_rule_based_ola
  end

  def remove_invalid_owner_id
    return unless task_reopened_now? && group_id && owner_id
    self.owner_id = nil unless account.agent_groups.where(user_id: owner_id, group_id: group_id, observer: false).exists?
  end

  def check_deactivated_agent?
    return unless task_reopened_now? && owner&.deactivated_agent?
    self.owner_id = nil
  end

  def service_form_name
    "#{taskable_type_mod}_task_form"
  end

  def taskable_type_mod
    @taskable_type_mod ||= taskable_type.demodulize.downcase
  end

  def manual_ola?
    (ola_policy_id.present? || journey_task?) && manual_ola == true
  end

  # Validate that due_date cannot be updated by non-manual source once manual_ola is set
  def validate_due_date_manual_override
    return unless due_date_changed?
    return unless manual_ola == true
    return if source.to_sym == :manual

    # Reject non-manual updates to due_date when manual_ola is true
    errors.add(:due_date,
      "cannot be updated: transitioning from 'manual' source to '#{source}' source is not allowed. " \
      "Allowed sources for 'manual' state: manual")
  end

  def condition_for_dueby?
    ola_policy_id_changed? || task_status_changed_off_to_on? || task_status_changed_off_to_completed? || group_id_changed?
  end

  def condition_for_resolution_time?
    task_status_changed_on_to_off? || task_status_changed_off_to_on? || group_id_changed? || ola_policy_id_changed?
  end

  def state_active?(state)
    case state
    when STATUS_KEYS_BY_TOKEN[:completed], STATUS_KEYS_BY_TOKEN[:blocked]
      false
    when STATUS_KEYS_BY_TOKEN[:open], STATUS_KEYS_BY_TOKEN[:inprogress]
      true
    else
      @statuses ||= Account.current.task_statuses_from_cache(taskable_type_mod)
      @statuses.find { |status| status.id.to_i == state }&.ola_timer_enabled?
    end
  end

  def task_status_changed_on_to_off?
    return false unless status_changed?
    past_status_active = state_active?(status_was)
    current_status_active = state_active?(status)
    past_status_active && !current_status_active
  end

  def task_status_changed_off_to_on?
    return false unless status_changed?
    past_status_active = state_active?(status_was)
    current_status_active = state_active?(status)
    !past_status_active && current_status_active
  end

  def task_status_changed_off_to_completed?
    return false unless status_changed?

    past_status_inactive = !state_active?(status_was)
    current_status_completed = status.eql?(STATUS_KEYS_BY_TOKEN[:completed])
    past_status_inactive && current_status_completed
  end

  def change_resolution_time_by_bhrs(from_time, to_time)
    if ola_policy && ola_policy_detail.override_bhrs
      updated_time = (to_time - from_time).round()
    else
      business_calendar_from_group = Group.business_calendar_from_group(group)
      updated_time = task_state.business_hrs_calculation(from_time, to_time, business_calendar_from_group)
    end
    task_state.resolution_time_by_bhrs = task_state.resolution_time_by_bhrs.to_i + updated_time
  end

  def get_past_group_if_any
    return group unless group_id_changed? && !new_record?
    group_id_was.present? ? Account.current.groups.find_by(id: group_id_was) : nil
  end

  def default_ola
    workspace.default_olas.where(parent_entity: taskable_type_mod_key_for_ola).first
  end

  def condition_out_of_favour_for_set_ola(force_set_ola)
    ola_policy.present? && !ola_policy.deleted? && !group_id_changed? &&
      !title_changed? && owner_id_changed? &&
      !(flexifield&.changed? || flexifield_1&.changed?) && !force_set_ola
  end

  def save_task_state
    # Only persist when ola_violated becomes false; when true, OLA worker will set it
    set_ola_violation_flag if task_state.ola_violated && !ola_violated?
    task_state.save
  end

  def collect_task_state_changes
    return unless new_record? || ola_policy_id_changed?
    @model_changes.merge!( { ola_policy_id: ola_policy.id, ola_policy_name: ola_policy.name, ola_workspace_id: ola_policy.workspace_id } )
    return if ola_policy_detail.override_bhrs
    business_calendar_config = Group.default_business_calendar(group)
    @model_changes.merge!( { business_calendar_id: business_calendar_config.id, business_calendar_name: business_calendar_config.name,  business_calendar_workspace_id: business_calendar_config.workspace_id } )
  end

  def set_ola_policy?(action)
    case action.to_sym
    when :create
      ola_enabled?
    when :update
      ola_policy_id.present? && !manual_ola?
    end
  end

  # Set `is_dependent_task` and `has_dependent_tasks` to `false` if they are nil.
  # to avoid issues with Hypertrail not accepting nil values and failing to return task activity response after task data migration.
  def set_task_sequencing_params
    self.is_dependent_task = false if is_dependent_task.nil?
    self.has_dependent_tasks = false if has_dependent_tasks.nil?
  end

  def push_parent_entity_changes_to_central
    taskable.push_association_to_central( parent_entity_changes )
  end

  def default_due_date
    add_date = journey_task? ? 3.days.from_now : 1.day.from_now
    Time.roll_forward(add_date).to_date.to_s
  end

  def validate_required_fields?
    journey_task? ? !skip_form_field_validation : super
  end

  # Collect formula field changes from itil_task_additional_data's previous_changes (after autosave).
  # Follows the same pattern as catalog item — reads persisted changes, merges into @model_changes,
  # and emits central changes with FORMULA_FIELD_FLAG for activity transformers.
  def collect_formula_field_changes
    return unless custom_fields?
    formula_changes = construct_formula_model_changes(formula_storage_model)
    return if formula_changes.blank?

    @model_changes.merge!(formula_changes)
    @central_changes[:custom_fields] ||= []

    formula_changes.each do |column_name, (_old_val, new_val)|
      field = custom_field_name_to_field[column_name.to_s]
      next unless field

      value = new_val || Enrichment::Constant::NONE
      changes = [Enrichment::Constant::DONT_CARE_VALUE, value]
      entry = { name: field.label, value: changes, field_name: field.name }
      entry[::Enrichment::Constant::FORMULA_FIELD_FLAG] = true
      @central_changes[:custom_fields].push(entry)
      @task_changes_for_workflow[field.name] = changes if Thread.current[:"va_action_#{id}_#{Account.current.id}"]
    end
  end
end
