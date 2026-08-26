class Itil::Release < ApplicationRecord
  include ParserUtil
  include Itil::ReleaseConstants
  include Itil::Pcr
  include Itil::ApiCommonMethods
  include PlanningConcern
  include Workload::StatusCategoryConcern
  include Itil::TaskChangeIntegrationMethods
  include Workspace::NonArchivedScope
  include ::InstanceManagementConcerns::FairUsagePolicy

  self.table_name = "itil_releases"
  
  self.primary_key = :id

  attr_accessor :name , :nscname, :change_id, :changed_by_observer
  attr_writer :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time ,
              :work_start_date_date, :work_end_date_date, :work_start_date_time, :work_end_date_time
  
  xss_sanitize only: [:subject], plain_sanitizer: [:subject]
  # unhtml_it :description

  #Associations

  has_one :build_plan, class_name: 'Itil::BuildPlan', dependent: :destroy
  has_one :test_plan, class_name: 'Itil::TestPlan', dependent: :destroy
  has_one :release_state, class_name: 'Itil::ReleaseState', dependent: :destroy
  has_one :custom_field, class_name: 'Itil::ReleaseCustField', dependent: :destroy, inverse_of: :release
  has_one :additional_data, class_name: "Itil::ReleaseAdditionalData", dependent: :destroy, inverse_of: :release

  has_many :itil_changes, class_name: 'Itil::Change'

  has_many :watchers, class_name: 'Itil::Watcher', as: :watchable, dependent: :destroy

  has_description_body table_name: 'itil_release_bodies'

  # Used for APIs
  belongs_to :requester_only_fetch_name, -> { select([:id, :name, :email, :last_name, :delta, :deleted, :mobile, :phone, :job_title, :freshid_user_id, :location_id, :vip_user, :helpdesk_agent]) },
    class_name: 'User', foreign_key: :requester_id
  belongs_to :responder_fetch_selected_only, -> { select([:id, :name, :email, :last_name, :deleted, :mobile, :phone, :delta]).where('users.helpdesk_agent = true') },
    class_name: 'User', foreign_key: :owner_id

  belongs_to :release_status, -> { where(custom_field_type: "Itil::ReleaseField") },
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"

  # Search related associations
  belongs_to :itil_module_status, -> { where(custom_field_type: "Itil::ReleaseField") },
    class_name: "Itil::Status", foreign_key: "status", primary_key: "status_id"
  has_one :itil_module_state , class_name: 'Itil::ReleaseState'
  has_one :task_dependency, -> { where(taskable_type: 'Itil::Release') }, class_name: 'Itil::ItTaskDependency',
    foreign_key: 'taskable_id', as: :taskable, dependent: :destroy
  delegate :tasks_dependency_type, to: :task_dependency, allow_nil: true

  delegate :completed_at, :assigned_at, :onhold_at, :inprogress_at, :incomplete_at, to: :release_state, allow_nil: true
  delegate :assign_customfield_values, :custom_field_names_hash, :custom_field_attribute,
    to: :custom_field, allow_nil: true

  #validations
  before_validation :form_dates, :set_default_values
  before_validation :check_deactivated_agent?, on: :update
  validate :validate_workspace
  validate :date_validation
  validates_inclusion_of :priority, in: PRIORITY_TOKEN_BY_KEY.keys, message: "should be a valid priority" 
  validates_inclusion_of :release_type, in: TYPE_NAMES_BY_KEY.keys, message: "should be a valid release type" 

  #callbacks
  before_create :save_release_state
  after_create :refresh_display_id
  after_create :update_change, if: :change_id

  after_update :detach_changes, :destroy_associated_ci, if: :deleted
  
  after_commit :create_calendar_event, on: :create, if: :owner_id
  after_commit :update_calendar_event, on: :update, unless: :deleted
  after_commit :delete_calendar_event, on: :update, if: :deleted
  after_commit :update_release_state, on: :update
  after_commit :detach_changes, on: :destroy, :unless => :deleted
  scope :unresolved, -> { where(["status not in (?)",Itil::ReleaseConstants::RESOLVED_STATUSES]) }
  scope :resolved, -> { where(["status in (?)", Itil::ReleaseConstants::RESOLVED_STATUSES]) }
  # Added this scope to maintain consistancy while searching in link_modules_controller
  scope :releases_for_changes, -> { where() }

  #nested_attributes
  accepts_nested_attributes_for :custom_field
  accepts_nested_attributes_for :additional_data

  #including rest of the associations and callbacks here
  include ::Itil::CommonMethods
  central_publishable central_target: :release, blueprint: Release::ReleaseBlueprint

  include FsRabbitMq::Publisher
  include ::Itil::Activities
  include ::SearchConcerns::EsIndex
  include ::Itil::Notification
  include Itil::TaskUpdatesForOlaConcern
  COUNT_INDEXED_FIELDS = [:additional_data_changes, :workspace_id, :account_id, :created_at, :deleted, :department_id, :group_id, :owner_id, :requester_id, :status, :release_type, :priority,
                           :approval_status, :planned_start_date, :planned_end_date, :work_start_date, :work_end_date]
  COUNT_INDEXED_METHODS = [:watcher_ids]

  class << self

    def find_by_param(token, account)
      find_by(display_id: token, account_id: account.id)
	  end

    def find_all_by_param(tokens)
      where(display_id: tokens)
    end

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

  def freshness
    owner ? :reply : :new
  end

  def rel_type_name
    Itil::ReleaseConstants.translate_release_type(release_type)
  end

  def priority_key
    PRIORITY_TOKEN_BY_KEY[priority]
  end

  def workflow_owner
    Va::Config::RELEASE_WORKFLOW
  end

  def reopened_now?
    open? && [COMPLETED, INCOMPLETE, INPROGRESS, ONHOLD].include?(model_changes[:status][0])
  end

  def onhold_again?
    onhold? && [COMPLETED, INCOMPLETE, INPROGRESS].include?(model_changes[:status][0])
  end

  def back_to_inprogress?
    inprogress? && [COMPLETED, INCOMPLETE].include?(model_changes[:status][0])
  end

  def back_to_incomplete?
    incomplete? && [COMPLETED].include?(model_changes[:status][0])
  end

  ["open?", "onhold?", "inprogress?", "incomplete?", "completed?"].each do |method|
    eval %(
        def #{method}
          status == "Itil::ReleaseConstants::#{method.chop.upcase}".constantize
        end
      )
  end

  def closed?
    self.completed?
  end

  def active?
    !completed?
  end

  def human_display_id
    "REL-#{display_id}"
  end

  def to_s
    begin
    "#{subject} (##{human_display_id})"
    rescue ActiveRecord::MissingAttributeError
      "#{id}"
    end
  end

  def list_changes(skip_multiple: false)
    return itil_changes.exclude_archived_ws unless skip_multiple
    itil_changes.exclude_archived_ws.first
  end

  def conversation(page = nil, no_of_records = 10, includes=[])
    notes.visible.newest_first.includes(includes).paginate(page: page, per_page: no_of_records)
  end

  def methods_for_as_json
    [:status_name, :priority_name, :requester_name, :owner_name, :group_name, :rel_type_name, :approval_status_name, :description, :associated_assets]
  end

  def es_v2_attachments
    attachments.map(&:content_file_name)
  end

  def build_plan_description
    build_plan.try(:description)
  end

  def test_plan_description
    test_plan.try(:description)
  end

  def approval_status_name
    Itil::Approval.translate_status_by_key(approval_status)
  end

  def to_esv2_json
    parameters = {
            root: false,
            tailored_json: true,
            methods: [ :description, :requester_details, :human_display_id, 
              :es_v2_attachments, :build_plan_description, :test_plan_description, :watcher_ids],
            only: [:workspace_id, :display_id, :subject, :account_id, :owner_id, :group_id,
              :requester_id, :deleted, :created_at, :updated_at, :department_id, :status, :release_type, :priority]
          }
    parameters[:only] << :category << :sub_category << :item_category if account.features_included?(:default_category)
    if additional_data.present?
      parameters[:methods] << :custom_global_dropdowns_tags << :custom_global_dropdowns_values << :custom_global_paragraphs << :custom_global_boolean_tags
    end
    as_json(parameters).merge(attachments: es_v2_attachments).merge(field_attributes).to_json
  end

 def method_missing(meth, *args, &blk)
     begin
       attr_name = meth.to_s.chomp("=").chomp("?")
       if is_a_custom_field?(attr_name)
         meth = meth.to_s.include?("=") ? "#{custom_column_name(attr_name)}="  : custom_column_name(attr_name)
         custom_field.send(meth, *args, &blk)
       else
         super
       end
     rescue Exception => e
       super
     end

   end

  def mail_notification
    {
      :module_created => {:notification_type => Itil::EmailNotification::RELEASE_CREATED},
      :agent_assigned => {:notification_type => Itil::EmailNotification::RELEASE_ASSIGNED_TO_AGENT},
      :module_closed => {:notify_agent => Itil::EmailNotification::RELEASE_CLOSED,
              :notify_requester => Itil::EmailNotification::NOTIFY_REQUESTER_WHEN_RELEASE_CLOSED,
              :notify_associated_agent => Itil::EmailNotification::NOTIFY_CHANGE_AGENT_WHEN_RELEASE_CLOSED,
              :notify_associated_requester => Itil::EmailNotification::NOTIFY_CHANGE_REQUESTER_WHEN_RELEASE_CLOSED
              }
    }
  end

  def to_liquid
    @itil_release_drop ||= Release::ReleaseDrop.new self
  end

  def method_missing(method, *args, &block)
    begin
      super
    rescue NoMethodError => e
      return custom_field_attribute(method, args, self) if custom_field_names_hash.include?(method.to_s.chomp("=").chomp("?"))
      raise e
    end
  end

  def changes_attribute_for_getter(attribute_type: :id, skip_multiple: false)
    results = list_changes(skip_multiple: skip_multiple)
    results.try(:map) { |obj| obj.send(attribute_type) } || results.try(attribute_type)
  end

  def to_xml(options = {})
     options[:indent] ||= 2
      xml = options[:builder] ||= Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => options[:include],:except => [:account_id, :priority, 
        :status, :release_type], :methods => xml_export_methods) do |xml|

        xml.custom_field do
          Workspace.current.release_fields.visible.custom_fields.includes(:nested_fields).each do |field|
            begin
              value = send(field.name) 
              xml.tag!(field.name.gsub(/[^0-9A-Za-z_]/, ''), value) unless value.blank?

             if(field.field_type == "nested_field")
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

  ## Export Related Methods Begin

  def view_privilege_key
    :view_releases
  end

  def edit_privilege_key
    :edit_releases
  end

  ## Export Related Methods End

  def release_type_hash
    {id: release_type, name: rel_type_name}
  end

  def parse_model_changes(model_changes)
    filtered_changes = {}
    model_changes.keys.each do |key|
      case key
        when :priority
          filtered_changes[key] = [
              Enrichment::Constant::DONT_CARE_VALUE,
              {id: model_changes[key].last, name: Itil::ReleaseConstants.translate_priority_name(model_changes[key].last)}
          ]
        when :status
          statuses = Itil::Status.itil_status_names_as_hash_from_cache(account, "release".freeze)
          filtered_changes[key] = [
              Enrichment::Constant::DONT_CARE_VALUE,
              {id: model_changes[key].last, name: statuses[model_changes[key].last]}
          ]
        when :release_type
          filtered_changes[key] = [
              Enrichment::Constant::DONT_CARE_VALUE,
              {id: model_changes[key].last, name: Itil::ReleaseConstants.translate_release_type(model_changes[key].last)}
          ]
        when :approval_status
          filtered_changes[key] = [
              Enrichment::Constant::DONT_CARE_VALUE,
              {id: model_changes[key].last, name: Itil::Approval.translate_status_by_key(model_changes[key].last)}
          ]
        else
          filtered_changes[key] = model_changes[key]
      end
    end
    filtered_changes
  end

    #used for API Change V2
  def self.filter_conditions(release_filter = nil, current_user = nil)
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
      completed:{
        conditions:{ status: COMPLETED, deleted: false}
      },
      incompleted:{
        conditions:{status: INCOMPLETE, deleted: false}
      },
      updated_since: {
        conditions: ['itil_releases.updated_at >= ? AND itil_releases.deleted = false', release_filter.try(:updated_since).try(:to_time).try(:utc)]
      }
    }
  end

  def associated_change_ids
    itil_changes.exclude_archived_ws.visible.pluck(:display_id)
  end

  def approval_status_hash
    {
        id: approval_status.to_i,
        name: Itil::Approval.translate_status_by_key(approval_status)
    }
  end

  def calendar_sync_integration_enabled?(installed_app)
    Account.current.calendar_integration? && installed_app.configs_allow_releases
  end

  def to_search_count_es_json
    Release::ReleaseBlueprint.render_as_hash(self, view: :release_search_count).merge(field_attributes(count_cluster_columns, global_count_cluster_columns)).to_json
  end

  def asset_details
    @asset_details ||= cmdb_config_items_hash(config_items)
  end

  def send_to_esv2(force_count_write = true)
    super(force_count_write)
  end

  def es_force_count_write?
    true
  end

  def release_association_fields
    Release::ReleaseBlueprint.render_as_hash(self, view: :association_search_fields)
  end

  def planning_fields_for_api
    [build_plan, test_plan]
  end

  def push_association_to_central(central_changes)
    @central_changes = central_changes
    push_to_central_v2
  end

  private

  def default_fup_limit
    50
  end

  def collect_model_changes
    super
    human_readable_planned_effort_in_model_changes
  end

  def es_v2_columns
    @@es_columns ||= Itil::ReleaseCustField.column_names.select { |v| v =~ /_re_/ }
  end

  def global_es_v2_columns
    @@es_global_columns ||= Itil::ReleaseField::GLOBAL_FIELD_COLUMNS.slice(:custom_number, :custom_date, :custom_decimal).values.flatten.uniq
  end

  def count_cluster_columns
    @@count_cluster_columns_v2 ||= Itil::ReleaseCustField.column_names.select { |v| v =~ /(string_re_|datetime_re_|boolean_re_|long_re_|decimal_re_)/ }
  end

  def global_count_cluster_columns
    @@global_count_cluster_columns_v2 ||= Itil::ReleaseField::GLOBAL_FIELD_COLUMNS.slice(:custom_checkbox, :custom_date, :custom_dropdown, :custom_number, :custom_decimal).values.flatten.uniq
  end

  def count_es_columns
    @@count_es_release_columns ||= [:category, :sub_category, :item_category].concat(count_cluster_columns.map(&:to_sym)).concat(COUNT_INDEXED_FIELDS)
  end

  def set_default_values
    self.status = OPEN unless (Itil::Status.status_names_by_key(account,"release").value?(self.status) or release_status.try(:deleted?))
    self.subject ||= ''
    self.priority ||= PRIORITY_KEYS_BY_TOKEN[:low]
    self.release_type ||= TYPE_KEYS_BY_TOKEN[:minor]
  end

  def refresh_display_id
    if display_id.nil?
      self.display_id = Itil::Release.find_by(id: id).display_id
    end
  end

  def detach_changes
    self.itil_changes.each do |change|
      change.update(:release_id => nil)
    end
  end

  def update_change
    change = account.itil_changes.find_by(display_id: change_id)
    change.update(release_id: id)
  end

  def save_release_state
    build_release_state
    release_state.attributes = { assigned_at: (Time.zone.now if owner_id),
      onhold_at: (Time.zone.now if onhold?), inprogress_at: (Time.zone.now if inprogress?),
      incomplete_at: (Time.zone.now if incomplete?), completed_at: (Time.zone.now if completed?) }
    release_state.status_updated_at = Time.zone.now
  end

  def update_release_state
    release_state.assigned_at = Time.zone.now if (model_changes.key?(:owner_id) && owner &&
                                                  !release_state.assigned_at)

    if model_changes.key?(:status)
        attributes = case
        when reopened_now?
          %w{completed_at incomplete_at inprogress_at onhold_at}
        when onhold_again?
          %w{completed_at incomplete_at inprogress_at}
        when back_to_inprogress?
          %w{completed_at incomplete_at}
        when back_to_incomplete?
          %w{completed_at}
        else
          %w{}
        end
    attributes.each {|a| release_state[a] = nil}
    release_state.onhold_at = Time.zone.now if onhold?
    release_state.inprogress_at = Time.zone.now if inprogress?
    release_state.incomplete_at = Time.zone.now if incomplete?
    release_state.completed_at = Time.zone.now if completed?
    release_state.status_updated_at = Time.zone.now
     end
    release_state.save
  end

  def generate_activity_hash
  activity_hsh = {
  :initial => {:owner => requester, :description => 'itil.activities.releases.new_release.long',
    :short_desc => 'itil.activities.releases.new_release.short', :activity_data => {}},
  :status => {:owner => User.current, :description => 'itil.activities.releases.status_change.long',
    :short_desc => 'itil.activities.releases.status_change.short',
    :activity_data => {'status_name' => status_name}},
  :priority => {:owner => User.current, :description => 'itil.activities.releases.priority_change.long',
    :short_desc => 'itil.activities.releases.priority_change.short',
    :activity_data => {'priority_name' => priority_name}},
  :deleted => {:owner => User.current, :description => (
    deleted ? 'itil.activities.releases.deleted.long' : 'itil.activities.releases.restored.long'),
    :short_desc => (deleted ? 'itil.activities.releases.deleted.short' :
                  'itil.activities.releases.restored.short'), :activity_data => {'release_id' => display_id}},
  :owner_id => {:owner => User.current, :description => (
    owner ? ((model_changes[:owner_id] && model_changes[:owner_id][0].nil?) ?
                      'itil.activities.releases.assigned.long' : 'itil.activities.releases.reassigned.long') :
                      'itil.activities.releases.assigned_to_nobody.long'),
    :short_desc => owner ? 'itil.activities.releases.assigned.short' :
                      'itil.activities.releases.assigned_to_nobody.short', :activity_data => owner ?
                      {'eval_args' => {'responder_path' => ['responder_path',
                      {'id' => owner.id, 'name' => owner.name}]}} : {}},
  :department_id => {:owner => User.current, :description => msp_content('itil.activities.problem.department_update.long'),
                  :short_desc => msp_content('itil.activities.problem.department_update.short'),
                  activity_data: {'name' => department.try(:name).presence || 'none'}},
  planned_start_date: { owner: User.current,
                           activity_data: { 'eval_args' => { 'planned_start_date' => ['format_date_for_activity', planned_start_date.to_i] } }
                          }.merge!(get_field_desc(:planned_start_date)),
  planned_end_date: { owner: User.current,
                         activity_data: {'eval_args' => {'planned_end_date' => ['format_date_for_activity', planned_end_date.to_i]}}
                        }.merge!(get_field_desc(:planned_end_date)),
  planned_effort: { owner: User.current,
                       activity_data: {'planned_effort' => planned_effort}
                      }.merge!(get_field_desc(:planned_effort))
  }.merge(category_activity_hash :releases)
  activity_hsh.merge!({
    workspace_id: { owner: User.current, description: 'itil.activities.releases.workspace_change.long', short_desc: 'itil.activities.releases.workspace_change.short', activity_data: { 'workspace_name' => workspace_name, 'workspace_id': workspace.display_id } }
  }) if Workspace.multi_workspace_mode?
  activity_hsh
  end

  def get_field_desc(field)
    value_present = send(field).present?
    desc = "itil.activities.releases.#{field}_change"
    { description: value_present ? desc + ".long" : desc + ".long_none",
      short_desc: value_present ? desc + ".short" : desc + ".short_none" }
  end

  def xml_export_methods
    method_arr = [:priority_name, :status_name, :requester_name, :owner_name, :group_name, :rel_type_name]
    method_arr << (msp_enabled? ? :company_name : :department_name)
    method_arr
  end
end
