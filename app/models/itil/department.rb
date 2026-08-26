class Itil::Department < ApplicationRecord
  self.table_name = 'itil_departments'
  xss_sanitize  only: [:name, :description], html_amp_sanitize: [:name, :description]
  include Rails.application.routes.url_helpers
  include Itil::SaveModelChanges
  include Cmdb::CmdbHelper
  include Search::ElasticSearchIndex
  include FsRabbitMq::Publisher
  include MspContentChange
  include ::UtilityConcerns::CentralService
  include LookupFields::ActsAs::Datasource
  include DataVersion::Model
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  include ::SearchConcerns::Esv2CentralSync
  include ::WorkspaceConcerns::DefaultWorkspaceGenerator
  # To be removed when deprecating ES v1
  #include Search::V2::Utils

  before_save :store_model_changes, :capture_old_domain_changes_for_central_payload

  # While adding more classes here make sure to update sandbox table_info
  has_fields flexifield_classes: ['DepartmentFormFieldData'], form_id: 'department_form_id'

  def flexifield
    self.flexifield_0
  end

  attr_accessor  :highlight_name, :import, :skip_domain_validation
  mod :departments
  #Before destroy callback order should not be changed
  before_destroy :check_portal_present, :remove_primary_email_config_role, :get_department_users, :destroy_department_users

  belongs_to_account
  belongs_to :head, class_name: 'User'
  belongs_to :prime_user, class_name: 'User'
  has_one :portal, class_name: 'Portal'
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  has_many :department_domains, -> { where(domain_source: Itil::Domain::DOMAIN_SOURCE[:department]) }, 
    class_name: 'Itil::Domain', dependent: :delete_all
  accepts_nested_attributes_for :department_domains, allow_destroy: true
  has_many :department_users, class_name: 'Itil::DepartmentUser'
  has_many :users, -> { order 'users.name ASC, users.string_uc02 ASC'}, through: :department_users
  has_many :config_items, class_name: 'Cmdb::ConfigItem'
  has_many :ci_relationships, as: :primary, class_name: "Cmdb::CiRelationship", dependent: :destroy
  has_many :reverse_ci_relationships, as: :secondary, class_name: "Cmdb::CiRelationship", dependent: :destroy
  has_many :tickets, class_name: "Helpdesk::Ticket", foreign_key: :department_id_value
  # rubocop:disable all
  has_many :email_configs, -> { order("primary_role desc") }
  # rubocop:enable all
  has_one  :primary_email_config, -> { where(primary_role: true) }, class_name: 'EmailConfig'

  has_many :problems, class_name: 'Itil::Problem'
  has_many :itil_changes, class_name: 'Itil::Change'
  has_many :releases, class_name: 'Itil::Release'
  has_many :purchase_orders, class_name: "Pom::PurchaseOrder", foreign_key: :department_id


  has_many :requester_accesses, -> {
    where(requester_accesses: { permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:department] })
  }, class_name: 'Itil::RequesterAccess', foreign_key: :permissible_id
  has_many :accesses, through: :requester_accesses, before_remove: :remove_associated_accesses, dependent: :destroy

  default_scope { order(:name) }

  alias_attribute :title, :name

  after_save :set_head_user_privileges, :capture_new_domain_changes_for_central_payload

  after_destroy :set_head_user_privileges, :filter_req_gp_events

  after_commit :check_and_update_indices, on: :update
  
  after_commit :nullify_dependent, on: :destroy
  # To be removed when deprecating ES v1
  after_commit ->(obj) { obj.send_to_esv2 }, on: :create

  after_commit ->(obj) { obj.send_to_esv2_worker("destroy") }, on: :destroy
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  #has_many :department_folders, class_name: 'Solution::DepartmentFolder', dependent: :destroy

  validates_presence_of :name
  validate :validate_domain_names, if: Proc.new{ @domain_names.present? }
  validate :validate_head_and_prime_user, on: [ :create, :update ]
  validate :validate_workspace_id, on: [:create, :update]
  before_save :set_department_domains_attribute

  central_publishable central_target: :department, blueprint: Itil::DepartmentBlueprint
  acts_as_datasource es_template: :departments_auto_complete, es_template_msp: :full_text_search, finder: ['itil_departments.name'], finder_msp: ['itil_departments.name', 'workspaces.name'], select_only: [:id, :name, :workspace_id]

  handle_record_not_unique({ index: "index_itil_departments_on_account_id_name", message: { name: :taken } },
                           { index: "index_itil_departments_on_accid_wkspId_name", message: { name: :taken } })

  scope :custom_search, lambda { |search_string|
    where(["name like ?" ,"%#{search_string}%"]).select("name, id").limit(1000)
  }

  delegate :portal_url, to: :portal, allow_nil: true

  nilify_blanks only: [:description]

  NON_MSP_DEFAULT_FIELDS = ["prime_user_name","description"].deep_freeze
  FIELDS_CONTAIN_EMAIL = ["head_name", "prime_user_name"].deep_freeze

  VALID_DEPARTMENT_DOMAIN_REGEX = /^(?:(?!-)[A-Za-z0-9-]{1,63}(?<!-)\.)+[A-Za-z]{2,}$/

  def capture_old_domain_changes_for_central_payload
    @central_changes ||= {}
    @central_changes[:domains] = [ department_domains.map { |domain| domain.name if domain.persisted? } ]
  end

  def capture_new_domain_changes_for_central_payload
    dept_domains = department_domains.map(&:name)
    if @central_changes[:domains][0].difference(dept_domains).any? || dept_domains.difference(@central_changes[:domains][0]).any?
      @central_changes[:domains][0] = format_domains(@central_changes[:domains][0])
      @central_changes[:domains][1] = format_domains(dept_domains)
    else
      @central_changes = {}
    end
  end

  def format_domains(domains)
   domains.empty? ? nil : domains.join(', ')
  end

  def add_members(members)
    unless members.size.zero?
      members.each do |m|
        self.department_users.create!(:user_id => m)
      end
    end
  end

  #  Overridden method
  def self.lookup_choices_for(search_string, conditions, persona, include_workspace = false)
    results = super(search_string, conditions, persona, include_workspace)
    return results unless include_workspace
    results.each do |result|
      department = Account.current.departments.find_by(id: result[:id])
      result[:workspace] = build_workspace_object(department.workspace_id) if department
    end
    results
  end

  def custom_field
    result = super()
    result.each do |field_name, field_value|
      result[field_name] = field_value.utc if result[field_name].is_a?(Time)
    end
  end

  def detach_user(user)
    dept_user = department_users.find_by(user_id: user)
    if dept_user
      ActiveRecord::Base.transaction do
        [:head_id, :prime_user_id].each { |u_id| self.update_attribute(u_id, nil) if ( self.send(u_id.to_s).eql?(user)) }
        dept_user.destroy
      end
    end
  end

  def department_users_attributes=(dep_attributes)
    dep_attributes.each do |k,v|
      self[k] = v
      department_users.build({user_id: v}) if v.present? && !department_users.any? { |dept_user| dept_user.user_id.eql?(v.to_i) }
    end
  end

  def domain_names=(names)
    @domain_names = names
  end

  def domain_names
    @domain_names || department_domains.map(&:name).join(", ")
  end

  def to_s
    name
  end

  def to_esv2_json
    as_json({ root: false, tailored_json: true, methods: [:workspace_status, :workspace_name]}).merge(field_attributes).to_json
  end

  def as_json(options = {})
    return super(options) unless options[:tailored_json].blank?
    options[:methods] = [:head_name, :prime_user_name, :domain_names, :custom_field] unless options.has_key?(:methods)
    options[:except] = [:account_id]
    json_hsh = super options.merge(:root => "itil_department")
    %w(name description).each do |attribute|
      json_hsh['itil_department'][attribute] = CGI.unescapeHTML(json_hsh['itil_department'][attribute] || '')
    end
    json_hsh
  end

  def self.as_blueprint(options = {})
    Itil::DepartmentBlueprint.render_as_json(where(nil), options)
  end

  def head_name
    self.head.name if self.head
  end

  def prime_user_name
    self.prime_user.name if self.prime_user
  end

  def head_email
    head.email if head
  end

  def prime_user_email
    prime_user.email if prime_user
  end

  def friendly_email
    primary_email_config ? primary_email_config.friendly_email : account.default_friendly_email
  end

  #Fetching departments(id,name) as single MySQL object,instead of individual Active Record object.
  def self.get_departments(account = Account.current, workspace_id = nil)
    query = "select id, name from itil_departments where account_id = #{account.id}"
    query += " and workspace_id = #{workspace_id}" if workspace_id.present?
    ActiveRecord::Base.connection.execute(query)
  end

  def self.get_departments_by_ids(ids, account = Account.current)
    ids = ids.split(',').map(&:to_i) if ids.is_a?(String)
    connection.execute(sanitize_sql_array(["select id, name from itil_departments where account_id = ? AND id IN (?)", account.id, ids]))
  end

  # Mandatory methods for Gem - Begin
  def set_flexifield_form_id
    flexifield.form_id = custom_form.id 
  end

  def custom_form
    @custom_form ||= account.department_form_from_cache
  end

  def custom_field_aliases
    @custom_field_aliases ||= begin
      custom_form.active_fields.select { |field| field.custom == true }.map(&:name)
    end
  end

  def to_xml(options={})
    super options do |builder|
      builder.tag!(:domains, domain_names)
      builder.custom_field do
        custom_field.each do |name, value|
          builder.tag!(name,value) unless value.blank?
        end
      end
    end
  end

  def trigger_post_deletion_callbacks
    filter_req_gp_events
    nullify_dependent
  end

  def trigger_pre_deletion_callbacks
    remove_primary_email_config_role
    get_department_users
  end

  def invalid_domains
    @invalid_domains || []
  end

  def custom_fields
    self.custom_field.each_with_object({}) { |(k, v), hash| hash[(k.starts_with?('cf_') ? k[3..-1] : k)] = v }
  end

  def store_model_changes
    if flexifield.changed?
      @model_changes.merge!({flexifield_changes: flexifield.changes})
    end
  end

  def collect_model_changes
    super
    if @central_changes.has_key?(:flexifield_changes)
      custom_field_changes = []
      @central_changes[:flexifield_changes].each do |field_name,field_values|
        next unless  field_name.start_with?('cf')
        custom_field_changes.push({name: field_name,value: field_values })
      end
      @central_changes.delete(:flexifield_changes)
      @central_changes.merge!(custom_fields: custom_field_changes) if custom_field_changes.any?
    end
  end

  def custom_field_hash
      fields = Account.current.department_form_from_cache.custom_fields
      fields.each_with_object([]) do |cf, arr|
        arr.push({
                     name: cf.name,
                     column: cf.column_name,
                     label: cf.label,
                     value: custom_field[cf.name],
                     type: DepartmentFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[cf.type].to_s.sub('custom_', '')
                 })
      end
  end

  ## Lookup Handling
  def self.translated_key(key)
    datasource_prefix = LookupFields::Constants::I18N_PREFIX_DS
    i18n_key = Account.current.msp_enabled? ? "#{datasource_prefix}#{key}_msp" : "#{datasource_prefix}#{key}"
    I18n.t(i18n_key)
  end

  def self.support_choices
    User.current ? user_department_choices : account_department_choices
  end

  # Sandbox Sync related callbacks starts here
  def trigger_sb_pre_create
    store_model_changes
    set_department_domains_attribute
  end

  def trigger_sb_pre_modify
    store_model_changes
  end

  def trigger_sb_post_create
    set_head_user_privileges
    send_to_esv2
  end

  def trigger_sb_post_modify
    set_head_user_privileges
    check_and_update_indices
  end

  def trigger_sb_post_delete
    set_head_user_privileges
    send_to_esv2_worker("destroy")
    trigger_post_deletion_callbacks
    trigger_sb_central_changes
  end

  def trigger_sb_central_changes
    collect_model_changes
    push_to_central_v2
    update_version_timestamp
  end
  # Sandbox Sync related callbacks ends here

  def invalid_domains_present?
    dept_domains = domains_array(domain_names)
    dept_domains.each do |domain_name|
      return true if domain_name !~ VALID_DEPARTMENT_DOMAIN_REGEX
    end
    false
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= workspace_id
    params
  end

  def workspace_name
    workspace_id ? Account.current.workspaces_from_cache.find_by(display_id: workspace_id)&.name : nil
  end

  def workspace_status
    workspace_id ? Account.current.workspaces_from_cache.find_by(display_id: workspace_id)&.state : nil
  end

  private

  def self.user_department_choices
    User.current.departments.collect { |department| [department.name, department.id] }
  end

  def self.account_department_choices
    Itil::Department.get_departments.collect { |department| [department[1], department[0]] }
  end

  # update version for -
  # 1. create or name updated via name_changed?
  # 2. destroy
  def update_version_timestamp?
    !account.department_search_enabled? && (@model_changes&.include?(:name) || destroyed?)
  end

  def field_attributes
    return {} unless flexifield
    flexifield.attributes.slice(*es_dept_columns)
  end

  def es_dept_columns
    @@es_columns ||= DepartmentFormFieldData.column_names.select { |v| v =~ /^cf_(str|text|int)/ }
  end

  def check_and_update_indices
    update_assoc_es_indices if model_changes.include?(:name)
    send_to_esv2 if previous_changes.any? || flexifield.previous_changes.slice(*es_dept_columns).any?
  end

  def update_assoc_es_indices
    users.each { |user| user.update_application_user }
    SidekiqWorker.enqueue(UpdateAssociatedEsDocs, {base_class_name: self.class.name, base_object_id: id, associations: [:config_items, :users]}) if config_items.exists? || users.exists?
  end

  def nullify_dependent
    account.tickets.update_all_in_batches({ department_id_value: nil }, { department_id_value: id }, { with_delay: true, exec_method_name: { push_to_central_v2: nil }})
    # account.tickets.update_all_in_batches({ TicketConstants::DEPARTMENT_ID_COLUMN => nil }, { TicketConstants::DEPARTMENT_ID_COLUMN => self.id }, { exec_method_name: 'send_to_esv2', args: [true]})
    account.problems.update_all_in_batches({ department_id: nil }, { department_id: id }, { with_delay: true, exec_method_name: { send_to_esv2_and_central: [true] }})
    account.itil_changes.update_all_in_batches({ department_id: nil}, { department_id: id }, { with_delay: true, exec_method_name: { send_to_esv2_and_central: [true] }})
    account.releases.update_all_in_batches({ department_id: nil }, { department_id: id }, { with_delay: true, exec_method_name: { send_to_esv2_and_central: [true] }})
    account.config_items.update_all_in_batches({ department_id: nil}, { department_id: id }, { with_delay: true, exec_method_name: { send_to_esv2_and_central: nil }})
    account.purchase_orders.update_all_in_batches({ department_id: nil, updated_at: Time.now.utc }, { department_id: id }, { with_delay: true, exec_method_name: { push_to_central_v2: nil }})
    account.all_email_configs.update_all_in_batches({ department_id: nil, updated_at: Time.now.utc }, { department_id: id }, { with_delay: true, exec_method_name: { push_to_central_v2: nil }})
  end

  def set_head_user_privileges
    attributes_to_be_checked = [:prime_user]
    attributes_to_be_checked.each do |u|
      if saved_changes["#{u}_id"]
         safe_send(u.to_s).set_department_head_privilege if safe_send(u.to_s)
        remove_head_user_privileges(saved_changes["#{u}_id"][0]) if saved_changes["#{u}_id"][0] != nil
      end
    end
  end

  def remove_head_user_privileges(prev_id)
    user = account.users.find_by(id: prev_id)
    user.remove_department_head_privilege if user
  end

  def get_department_users
    @dep_users ||= self.department_users.pluck(:user_id)
  end

  def check_portal_present
    if portal.present?
      errors.add(:base, "#{name} department is associated with a portal and cannot be deleted.")
      throw(:abort)
    end
  end

  def remove_primary_email_config_role
    primary_email_config.update_attribute(:primary_role, false) if primary_email_config
  end

  def filter_req_gp_events
    #This method is to handle req grps for department destroy case. The callback in department_user wont get called in this case.
    @dep_users.each_slice(100) do |user_ids|
      SidekiqWorker.enqueue(Workers::AddRequesterToGroups, { :account_id => self.account_id, :user_ids => user_ids, :source => :department_destroy})
    end
  end

  def remove_associated_accesses(access)
    access.delete unless access.department_accesses.size > 1
  end

  def validate_required_fields?
    import ? false : super
  end

  def update_association_es?
    Search::Association::Department.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Search::Association::Department.fetch_custom_write_params(self)
  end

  def domains_array(domains)
    return @domains_array if defined?(@domains_array)
    domains ||= ""
    @domains_array = domains.split(",").map(&:strip).reject(&:blank?).map(&:downcase).uniq
  end

  def set_department_domains_attribute
    domain_names_provided = domains_array(@domain_names)
    department_domain_names_existing = department_domains.map { |d| [d.id, d.name] }.to_h
    return if domain_names_provided.empty? && department_domain_names_existing.empty?
    added_domains = domain_names_provided - department_domain_names_existing.values
    removed_domains = department_domain_names_existing.values - domain_names_provided
    self.department_domains_attributes = domains_list(added_domains, {}, false) + domains_list(removed_domains, department_domain_names_existing, true)
  end

  def validate_head_and_prime_user
    users_ids = [ head_id, prime_user_id ].compact
    return if users_ids.empty?
    active_users = account.users.where(id: users_ids).pluck(:id)
    errors.add(:base, I18n.t('itil.departments.prime_user_not_found')) and return false if prime_user_id && active_users.exclude?(prime_user_id)
    errors.add(:base, I18n.t('itil.departments.head_user_not_found')) and return false if head_id && active_users.exclude?(head_id)
  end

  # validate workspace_id
  def validate_workspace_id
    workspace = account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    return if workspace && WorkspaceStrategies::Visible.new(module_type: :departments, workspace: workspace).call
    errors.add(:client, I18n.t('cmdb.import.errors.invalid_workspace'))
  end

  def domains_list(domains_list_modified, domains_list_existing, destroy)
    domains_list_modified.collect do |domain|
      { id: domains_list_existing.key(domain), name: domain, domain_source: Itil::Domain::DOMAIN_SOURCE[:department], _destroy: destroy}
    end
  end

  def validate_domain_names
    return if skip_domain_validation
    error_domains = []
    existing_domains = []
    domains = domains_array(@domain_names) - self.department_domains.map(&:name)
    return if domains.empty?
    existing_department_domains = account.department_domains.includes(:department).where(name: domains).group_by(&:name)
    domains.each do |domain_name|
      if existing_department_domains[domain_name]
        existing_domains << { name: domain_name, department_name: existing_department_domains[domain_name].first.department.name }
      elsif domain_name !~ VALID_DEPARTMENT_DOMAIN_REGEX
        error_domains << domain_name 
      end
    end

    errors.add(:domain_names,I18n.t("department.errors.invalid_domains", invalid_domains: error_domains.join(", "))) if error_domains.any?
    errors.add(:domain_names,I18n.t("#{msp_content('department.errors.existing_domains')}", domains_list: existing_domains.map { |d| "#{d[:name]}(#{d[:department_name]})" }.join(", "))) if existing_domains.any?
    @invalid_domains = error_domains + existing_domains.map { |d| d[:name] }
  end

  def config_module_type
    :DepartmentConfiguration
  end

  def destroy_department_users
    self.department_users.find_each do |department_user|
      department_user.department_destroyed = true
      department_user.destroy
    end
  end
end
