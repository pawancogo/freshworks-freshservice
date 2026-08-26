class Group < ApplicationRecord
  self.primary_key = :id
  
  xss_sanitize  only: [:name, :description], html_amp_sanitize: [:name, :description]
  belongs_to_account
  include Cache::Memcache::Group
  include Redis::RedisKeys
  include Redis::OthersRedis
  include BusinessCalendarExt::Association
  include FsRabbitMq::Publisher
  include ::UtilityConcerns::CentralService
  include AgentAvailabilityUtil
  include ::InfraConcerns::BigBrother
  include SecurityNotification
  include Groups::ChannelAssociation
  include DataVersion::Model
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::NonArchivedScope
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  include LookupFields::ActsAs::Datasource

  validate :validate_leader, if: -> { Account.current.secret_groups_enabled? && restricted_group? }
  before_destroy :leaders, if: -> { Account.current.secret_groups_enabled? && restricted_group? }
  after_commit :clear_cache
  after_commit  :create_round_robin_list, on: :create, :if => :round_robin_enabled?
  after_commit :update_round_robin_list, on: :update, if: :agent_group?
  after_commit :delete_round_robin_list, on: :destroy, if: :agent_group?
  after_commit :nullify_dependent, on: :destroy
  after_commit :destroy_ticket_responders, on: :update,  if: :ocs_schedule_id_removed?
  after_commit :update_ocs, on: :update, if: :update_ocs?
  before_save :unset_approval_required, if: -> { agent_group? && approval_required? }
  before_save :create_model_changes
  after_save :sync_fid_product_group, if: -> { agent_group? && product_group_sync_enabled? && !( Account.current.aloha_signup? ) }
  before_save :set_existing_agent_group_ids, if: -> { agent_group? && product_group_sync_enabled? }
  after_destroy :delete_fid_product_group, if: -> { agent_group? && product_group_sync_enabled? }
  after_update :remove_leaders, if: -> { Account.current.secret_groups_enabled? && agent_group? }
  after_update :autoapprove_pending_approvals, if: -> { Account.current.secret_groups_enabled? && agent_group? }
  after_destroy :update_shared_dashboards, :delete_ocs_schedule
  central_publishable central_target: :group, blueprint: GroupBlueprint
  before_save_for_account :set_workspace_id, if: -> { workspace_id.nil? && agent_group? }, mode: :itsm
  before_save_for_account :set_global_ws_id, if: -> { workspace_id.nil? && agent_group? }, mode: :msp
  before_save_for_account :set_business_function, if: -> { business_function.nil? && agent_group? }, mode: :msp
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  validates_presence_of :name

  handle_record_not_unique(index: "index_groups_on_account_type", message: { name: :taken })
  
  has_many :agent_groups , class_name: "AgentGroup", foreign_key: "group_id", dependent: :destroy, inverse_of: :group
   
  has_many :agents, -> { where(["users.deleted=?", false]).order('users.name' => 'asc', 'users.string_uc02' => 'asc') }, through: :agent_groups, source: :user
  has_many :tickets, class_name: 'Helpdesk::Ticket'
  has_many :email_configs
  has_many :tasks, class_name: "Itil::ItTask"
  has_many :ticket_responders, class_name: 'Helpdesk::TicketResponder', foreign_key: :object_id, inverse_of: :group

  belongs_to :escalate , class_name: "User", foreign_key: "escalate_to"
  belongs_to :business_calendar, -> { where(deleted: false) }, inverse_of: :groups
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :groups

  has_many :group_accesses, class_name: 'Helpdesk::GroupAccess'
  has_many :accesses, through: :group_accesses, before_remove: :remove_associated_accesses, dependent: :destroy
  has_many :approval_module_mappings, as: :actionable, class_name: 'ApprovalModuleMapping', dependent: :destroy
  has_many :catalog_items_mapping, -> { where(catalog_group_visibilities: { group_type: Catalog::GroupVisibility::GROUP_TYPE[:agent_group] }) }, class_name: "Catalog::GroupVisibility", foreign_key: :group_id, dependent: :destroy
  has_many :servicebot_mappings, class_name: 'ServicebotMappings', foreign_key: :mappable_id, dependent: :destroy, inverse_of: :group
  attr_accessor :requested_by, :existing_user_ids

  alias_attribute :title, :name

  after_destroy :restricted_group_delete_notification, if: -> { Account.current.secret_groups_enabled? && restricted_group? && allow_restricted_groups_notification? }
  after_commit :deactivate_widgets, on: [:destroy,:update], if: :disable_agent_availability_widgets
  after_commit :restricted_group_admin_notification, if: -> { Account.current.secret_groups_enabled? && previous_changes.include?(:restricted) && agent_group? && allow_restricted_groups_notification? }
  after_commit :clear_unaccessible_group_ids_cache, if: -> { Account.current.secret_groups_enabled? && agent_group? }
  after_commit :approval_required_enabled_for_rest_grp_notification, if: -> { Account.current.secret_groups_enabled? && previous_changes.include?(:approval_required) && agent_group? && allow_restricted_groups_notification? }

  accepts_nested_attributes_for :agent_groups, allow_destroy: true
  accepts_nested_attributes_for :approval_module_mappings, allow_destroy: true

  scope :active_groups_in_account, lambda { |account_id|
    joins(["inner join agent_groups on agent_groups.account_id = ? and
      agent_groups.group_id = `groups`.id and `groups`.account_id = ?
      inner join users ON agent_groups.account_id = ? and
      agent_groups.user_id = users.id and users.account_id = ?
      and users.helpdesk_agent = 1 and users.deleted = 0",account_id,account_id,account_id,account_id])
    .group("agent_groups.group_id")
  }
  
  liquid_methods :name

  scope :round_robin_groups, -> { where(ticket_assign_type: TICKET_ASSIGN_TYPE[:round_robin]) }
  scope :restricted, -> { where(restricted: true) }
  scope :approval_required_restricted, -> { where(type: 'Group'.freeze, restricted: true, approval_required: true) }
  scope :groups, -> { where(type: 'Group'.freeze) }
  scope :my_agent_groups, -> {
    my_workspaces_agent_groups
  }
  scope :my_workspaces_agent_groups, -> { joins([:agent_groups, :workspace]).where(agent_groups: { user_id: User.current.id, observer: 0}, type: 'Group', workspaces: { display_id: User.current.privileged_workspaces_cache(:manage_group_members_workload)}) }
  scope :responder_groups, -> {
    group_scoper = Workspace.current.global_workspace? ? Account.current.groups_from_cache : Workspace.current.groups_from_cache
    group_scoper.select { |group| group.ocs_schedule_id.present? }
  }
  scope :my_all_agent_groups, -> { joins(:agent_groups).where(agent_groups: { user_id: User.current.id, observer: 0}) }

  acts_as_datasource

  nilify_blanks only: [:description, :business_function]

  API_OPTIONS = {
    except: [:account_id, :email_on_assign, :import_id],
    include: {
      agents: {
        only: [:id, :name, :email, :created_at, :updated_at, :active, :customer_id, :job_title,
                  :phone, :mobile, :description, :time_zone, :deleted,
                  :helpdesk_agent, :external_id, :language, :address]
      }
    }
  }
    
  ASSIGNTIME = [
    [ :quarter,   900  ],
    [ :half,      1800 ],
    [ :one,       3600 ],
    [ :two,       7200 ],
    [ :four,      14400 ],
    [ :eight,     28800 ],
    [ :twelve,    43200 ],
    [ :day,       86400 ],
    [ :twoday,    172800 ],
    [ :threeday,  259200 ],
  ]

  TICKET_ASSIGN_TYPE = {default: 0, round_robin: 1, intelligent_assignment: 2}

  TICKET_ASSIGN_OPTIONS = [
                            ['group_ticket_options.default',         '0'],
                            ['group_ticket_options.round_robin',     '1'],
                            ['group_ticket_options.intelligent_assignment', '2']
                          ]
  #@REV: is this constant used anywhere? if not, can we remove it?
  TICKET_ASSIGN_OPTIONS_FS = [
                            [ TICKET_ASSIGN_TYPE[:default], 'admin.home.keywords.automatic_ticket_assignment'],
                            [ TICKET_ASSIGN_TYPE[:round_robin], 'admin.home.keywords.round_robin_assignment']
                          ]
  TICKET_ASSIGN_TYPE_NAME_BY_KEY = Hash[TICKET_ASSIGN_OPTIONS_FS.map { |i| [i[0], i[1] ] }]

  BUSINESS_FUNCTION_VALUES = {it: 'IT', infosec: 'Infosec', hr: 'HR', finance: 'Accounting & Finance', facilities: 'Facility/Office Administration', marketing: 'Sales & Marketing', legal: 'Legal', supply_chain_or_operations: 'Supply Chain/Operations', others: 'Others'}

  NON_IT_BUSINESS_FUNCTION_VALUES = BUSINESS_FUNCTION_VALUES.except(:it).deep_freeze

  BUSINESS_FUNC_WS_TEMPLATE_MAPPING = { 1 => 'it', 2 => 'hr', 3 => 'facilities', 4 => 'finance', 5 => 'legal', 6 => 'others', 7 => 'others' }

  BUSINESS_FUNCTION_SIGNUP_MAPPING = { it: 'it', hr: 'hr', facilities: 'facilities', finance: 'finance', legal: 'legal', all_purpose: 'others' }

  def disable_agent_availability_widgets
     if self.destroyed?
       return true
     else
       return (@model_changes.key?(:ticket_assign_type) and TICKET_ASSIGN_TYPE[:default].eql? self.ticket_assign_type)
     end
  end
  
  def excluded_agents(account)
   pending_members = approval_module_mappings.agent_actions.requested.map(&:actionable_data) if account.secret_groups_enabled?
   all_agents = agents.map(&:id) + Array(pending_members)
   if all_agents.present?
    user_scoper.where(['users.helpdesk_agent = true and users.id not in (?)', all_agents])
   else
    user_scoper
   end
  end

  def set_existing_agent_group_ids
    self.existing_user_ids = agent_groups.where.not(id: nil).pluck(:user_id).map(&:to_s) # sets the previous state of user_ids in the group before_save
  end

  def sync_fid_product_group
    Rails.logger.info "[GroupSync] Starting sync for product group"
    Freshid::V2::Extensions::Group::GroupSyncService.new(self).sync_fid_product_group
  end

  def delete_fid_product_group
    Freshid::V2::Extensions::Group::GroupSyncService.new(self).delete_fid_product_group
  end

  def self.ticket_assign_options
    TICKET_ASSIGN_OPTIONS.map {|t| [I18n.t(t[0]),t[1]]}
  end
	
	def self.online_ivr_performers(group_id)
		# optimize
		return [] if (group = find_by(id: group_id)).blank?
		group.agents.technicians.visible.online_agents
	end
	
	def self.busy_ivr_performers(group_id)
		# optimize
		return [] if (group = find_by(id: group_id)).blank?
		group.agents.technicians.visible.busy_agents
	end

  def remove_associated_accesses(access)
    return unless access.solution_group_access?
    return if access.group_accesses.size > 1
    access.destroy
  end

  def all_agents_list(account)
    account.agents_from_cache
  end
  
  def to_liquid
    { 
      "name"  => name,
      "assign_time_mins" => (assign_time || 0).div(60)
    }
  end

  def to_xml(options = {})
    options.merge!(API_OPTIONS)
    super(options)
  end

  def as_json(options = {})
    return super(options) if options[:tailored_json]
    options.merge!(API_OPTIONS)
    json_hash = super (options)
    json_hash["group"].except!("observer_notification") unless account.agent_assignability_enabled?
    json_hash["group"].except!("restricted") unless account.secret_groups_enabled?
    json_hash["group"].except!("approval_required") unless account.secret_groups_enabled?
    json_hash["group"].except!("business_function")
    json_hash
  end

  def next_available_agent(workspace = nil)
    return nil unless round_robin_enabled?

    return fetch_agent_from_round_robin unless account.msp_account_with_client_acl?
    available_agents = workspace.agents_from_cache
    return nil if available_agents.count.zero?
    selected_agent_user_id = get_others_redis_list(round_robin_key).detect { |user_id| available_agents.any? { |agent| agent.user_id == user_id.to_i } }
    return nil unless selected_agent_user_id
    $redis_others.pipelined do
      delete_agent_from_round_robin(selected_agent_user_id)
      set_others_redis_rpush(round_robin_key, selected_agent_user_id)
    end
    available_agents.find { |agent| agent.user_id == selected_agent_user_id.to_i }
  end

  def observer_notification_enabled?
    account.agent_assignability_enabled? && observer_notification
  end
  def round_robin_enabled?
    (Account.current || self.account).features_included?(:round_robin) && (ticket_assign_type == TICKET_ASSIGN_TYPE[:round_robin])
  end
  def intelligent_assignment_enabled?
    (Account.current || account).route_iq_enabled? && (ticket_assign_type == TICKET_ASSIGN_TYPE[:intelligent_assignment])
  end
  def round_robin_queue
    get_others_redis_list(round_robin_key)
  end

  def remove_agent_from_round_robin(user_id)
    delete_agent_from_round_robin(user_id) 
  end

  def round_robin_key
    GROUP_ROUND_ROBIN_AGENTS % { :account_id => self.account_id, 
                               :group_id => self.id}
  end

  def add_or_remove_agent(user_id, add=true)
    newrelic_begin_rescue {
      $redis_others.multi do 
        $redis_others.lrem(round_robin_key,0,user_id)
        $redis_others.lpush(round_robin_key,user_id) if add
      end
    }
  end

  # Sandbox Sync related callbacks starts here
  def trigger_sb_pre_delete_callbacks
    nullify_dependent
  end

  def trigger_sb_post_delete_callbacks
    clear_cache
    delete_round_robin_list
    trigger_sb_central_changes
    destroy_prod_approvals
  end

  def trigger_sb_post_create_callbacks
    clear_cache
    create_round_robin_list
    restricted_group_admin_notification if Account.current.secret_groups_enabled? && agent_group? && @model_changes.include?(:restricted)
    approval_required_enabled_for_rest_grp_notification if Account.current.secret_groups_enabled? && @model_changes.include?(:approval_required) && agent_group?
    validate_timestamp_update
  end

  def trigger_sb_post_modify_callbacks
    clear_cache
    create_model_changes(true)
    update_round_robin_list
    restricted_group_admin_notification if Account.current.secret_groups_enabled? && agent_group? && @model_changes.include?(:restricted)
    approval_required_enabled_for_rest_grp_notification if Account.current.secret_groups_enabled? && @model_changes.include?(:approval_required) && agent_group?
    cancel_prod_approvals if Account.current.secret_groups_enabled? && agent_group?
    validate_timestamp_update
  end

  def trigger_sb_central_changes
    collect_model_changes
    push_to_central_v2
    validate_timestamp_update
  end
  # Sandbox Sync related callbacks ends here

  def parse_model_changes(_changes)
    if _changes.has_key?(:ticket_assign_type)
      # 0 (default) => false, 1 (round_robin) => true, 2 (intelligent_assignment) => true
      _changes[:auto_ticket_assign] = _changes.delete(:ticket_assign_type).map { |x| x.to_i > 0 }
    end
    if _changes.has_key?(:assign_time)
      _changes[:unassigned_for] = _changes.delete(:assign_time)
    end 
    if _changes.has_key?(:business_calendar_id)
       _changes[:business_hours_id] = _changes.delete(:business_calendar_id)
    end
    _changes 
  end

  def assignable_agent_groups
    agent_groups.where(observer: false).includes(:user)
  end

  def push_to_central_v2?
    @central_changes.present? || central_v2_operation.eql?(:destroy)
  end

  def check_model_changes?
    true
  end

  def leaders
    @leaders = agent_groups.includes(:user).where(leader: true).map(&:user)
    @leaders
  end

  def agent_group?
    type == 'Group'.freeze
  end

  def includes_agent?(user_id, workspace_id = nil)
    query_hsh = { user_id: user_id, observer: false }
    query_hsh[:workspace_id] = WorkspaceStrategies::Helpers::AgentGroup.fetch('workspace_id_inclusion', workspace_id) if workspace_id.present?
    agent_groups.where(query_hsh).exists?
  end

  def schedule?
    ocs_schedule_id?
  end

  def business_calendar_changed?
    previous_changes.include?(:business_calendar_id) && (previous_changes[:business_calendar_id][0] != previous_changes[:business_calendar_id][1])
  end

  def ocs_schedule_id_removed?
    previous_changes.include?(:ocs_schedule_id) && previous_changes[:ocs_schedule_id][0] && !previous_changes[:ocs_schedule_id][1]
  end

  def user_addition_on_approval(approval_mapping)
    agent_group = agent_groups.find_or_initialize_by(user_id: approval_mapping.actionable_data)
    agent_group.observer = approval_mapping.observer_added? || agent_group.observer
    agent_group.leader = approval_mapping.leader_added? && restricted?
    agent_group.requested_by = approval_mapping.approvals.first.user
    agent_group.workspace_id = approval_mapping.workspace_id
    agent_group.save
  end

  def disable_add_agent_approval_on_approval
    self.approval_required = false
    save
  end

  def awaiting_disable_add_agent_approval?
    approval_module_mappings.disable_add_agent_approval.requested.count != 0
  end

  def awaiting_disable_add_agent_approval
    approval_module_mappings.disable_add_agent_approval.requested
  end

  def awaiting_disable_restriction_approval
    approval_module_mappings.disable_restriction_approval.requested
  end

  def awaiting_delete_restricted_group_approval
    approval_module_mappings.delete_restricted_group_approval.requested
  end

  def admin_approvals_pending?
    approval_module_mappings.admin_actions.requested.present?
  end

  def collect_properties_v2(options = {})
    @actor = Enrichment::Actor.new({id: requested_by.id, name: requested_by.name}) if requested_by
    super(options)
  end

  def iris_agent_ids
    observer_notification_enabled? ? agents.pluck(:user_id) : assignable_agent_groups.map(&:user_id)
  end

  def self.fetch_business_function(workspace)
    workspace.preferences['business_function'] || BUSINESS_FUNC_WS_TEMPLATE_MAPPING[workspace.template_type]
  end

  ## Lookup Handling - For Assets - Begin
  def self.lookup_choices_for(search_string, conditions, persona, _include_workspace = false)
    lookup_search(search_string, conditions, persona)&.map { |group| {id: group.id, value: group.name} }
  end

  def self.translated_key(key)
    I18n.t("#{LookupFields::Constants::I18N_PREFIX_DS}#{key}")
  end

  def self.lookup_clause(conditions = [], persona = nil, search = false)
    lookup_scoper.select(select_only)
  end

  def self.lookup_scoper(persona = nil)
    my_all_agent_groups
  end
  ## Lookup Handling - For Assets - End

  private

  def product_group_sync_enabled?
    BaseRedis.get_key(Redis::RedisKeys::AMS_PRODUCT_GROUP_SYNC_DISABLED) != 'true'
  end

  def validate_timestamp_update
    update_version_timestamp if instance_of?(Group)
  end

  def user_scoper
    if Account.current.multi_workspace_mode?
      Workspace.current.users.technicians
    else
      Account.current.users.technicians
    end
  end

  def clear_unaccessible_group_ids_cache
    return unless previous_changes.key?(:restricted) || (restricted && transaction_include_any_action?([:destroy]))
    account = Account.current
    account.agents.includes(:user).find_each(batch_size: 100) do |agent|
      MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:unaccessible_group_ids, account.id, agent.user.id))
    end
  end

  def create_round_robin_list
    user_ids = self.agent_groups.available_agents.map(&:user_id)
    set_others_redis_lpush(round_robin_key, user_ids) if user_ids.any?
  end

  def update_round_robin_list
    return unless @model_changes.key?(:ticket_assign_type)
    round_robin_enabled? ? create_round_robin_list : delete_round_robin_list
  end

  def delete_round_robin_list
    remove_others_redis_key(round_robin_key)
  end 

  def delete_agent_from_round_robin(user_id) #new key
      get_others_redis_lrem(round_robin_key, user_id)
  end

  def create_model_changes(post_callback=false)
    if post_callback
      @model_changes = saved_changes
    else
      @model_changes = changes
    end
  end

  def old_round_robin_key
    GROUP_AGENT_TICKET_ASSIGNMENT % {:account_id => self.account_id, 
                            :group_id => self.id}
  end

  def new_round_robin_key
    GROUP_ROUND_ROBIN_AGENTS % { :account_id => self.account_id, 
                               :group_id => self.id}
  end

  def nullify_dependent
    SidekiqWorker.enqueue(NullifyGroupDependents, { deleted_group_id: id, ticket_nullify_params: ticket_nullify_params } )
    destroy_ticket_responders unless ocs_schedule_id.nil?
  end

  def ticket_nullify_params
    if schedule?
      ep_params = { deleted_group_id: id, del_gp_sch_id: ocs_schedule_id }
      { exec_method_name: { send_to_esv2_and_central: [true], trigger_ep_on_responder_delete: [ep_params] } }
    else
      { exec_method_name: { send_to_esv2_and_central: [true] }}
    end
  end

  def restricted_group?
    agent_group? && restricted?
  end

  def update_association_es?
    Search::Association::Group.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Search::Association::Group.fetch_custom_write_params(self)
  end

  def deactivate_widgets
      SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {group: id, current_user_id: User.current.id,
      module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], deleted: destroyed?})
  end

  def update_shared_dashboards
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {group_deleted: id, current_user_id: User.current.id})
  end

  def delete_ocs_schedule
    Ocs::Worker::DeleteSchedule.enqueue({schedule_id: ocs_schedule_id}) unless ocs_schedule_id.nil?
  end

  def destroy_ticket_responders
    SidekiqWorker.enqueue(Ticket::TicketRespondersDestroyWorker, {object_id: id, object_name: name, ocs_schedule_id: ocs_schedule_id, workspace_id: workspace_id, object_type: :group })
  end

  def update_ocs?
    Account.current.oncall_scheduling_enabled? && ocs_schedule_id?
  end

  def update_ocs
    Ocs::Worker::BusinessCalendarWorker.enqueue({schedule_id: ocs_schedule_id, business_calendar_id: business_calendar.id}) if business_calendar_changed? && business_calendar.present?
    Ocs::Worker::UpdateSchedule.enqueue({schedule_id: ocs_schedule_id, group_name: name, action: :sync_group_name}) if saved_change_to_attribute?(:name)
  end

  def validate_leader
    return if agent_groups.reject(&:marked_for_destruction?).map(&:leader).include?(true)
    errors.add(:base, I18n.t('group.invalid_group_leader'))
  end

  def unset_approval_required
    self.approval_required = false unless restricted?
    true
  end
  # rubocop:disable Style/RedundantSelf
  def remove_leaders
    return unless @model_changes.include?(:restricted) && !restricted?
    @grp_leaders = leaders.map(&:email)
    agent_groups.where(leader: true).map { |agent_group| agent_group.update({leader: false}) }
  end
  # rubocop:enable Style/RedundantSelf

  def autoapprove_pending_approvals
    return unless @model_changes.include?(:approval_required) && !approval_required? && approval_module_mappings.requested.present?
    SidekiqWorker.enqueue(ProcessPendingApprovals, {group_id: id})
  end

  def restricted_group_admin_notification
    admin_task_agents = account.admin_task_agents.map(&:email)
    leaders = @grp_leaders.present? ? @grp_leaders : self.leaders.map(&:email)
    admin_task_agents |= leaders
    changed_attributes = { performed_by: User.current, sandbox_enabled: false}
    if account.is_sandbox_account?
      changed_attributes[:sandbox_enabled] = true
      Sharding.select_shard_of(account.fetch_prod_account_id) do
        prod_account = Account.fetch_by_id(account.fetch_prod_account_id)
        changed_attributes[:prod_account_name] = prod_account.name
        changed_attributes[:prod_account_url] = prod_account.full_domain
      end
    end
    if restricted?
      @ms_team_config = Account.current.installed_app_data(:msteams)
      msteam_channel_converted_to_restricted if @ms_team_config
      @slack_config = account.installed_app_data(:service_bot_slack)
      slack_channel_converted_to_restricted if @slack_config
      changed_attributes[:action_key] = 'group_marked_restricted_info'
      subject = "mailer_notifier.security_notification.group_marked_restricted_subject"
    else
      if @model_changes["approval_required"] && @model_changes["approval_required"][0]
        changed_attributes[:approval_required] = true
        changed_attributes[:user_addition_auto_approve_info] = "disable_restricted_approved_user_addition_auto_approve_info"
        user_addition_approvals = approval_module_mappings.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition, :observer_addition, :observer_leader_addition)).requested
        changed_attributes[:users_to_be_added] = account.technicians.where(id: user_addition_approvals.map(&:actionable_data)).map { |user| { name: user.name, email: user.email } }
      end
      changed_attributes[:action_key] = 'group_marked_unrestricted_info'
      subject = "mailer_notifier.security_notification.group_marked_unrestricted_subject"
    end
    notify_admins(self, subject, 'agent_group_restricted_changed', changed_attributes, {to_emails: admin_task_agents})
  end

  def approval_required_enabled_for_rest_grp_notification
    return unless restricted? && approval_required?
    leader_emails = leaders.map(&:email)
    changed_attributes = { performed_by: User.current, sandbox_enabled: false}
    if account.is_sandbox_account?
      changed_attributes[:sandbox_enabled] = true
      Sharding.select_shard_of(account.fetch_prod_account_id) do
        prod_account = Account.fetch_by_id(account.fetch_prod_account_id)
        changed_attributes[:prod_account_name] = prod_account.name
        changed_attributes[:prod_account_url] = prod_account.full_domain
      end
    end
    changed_attributes[:action_key] = 'group_marked_approval_required_info'
    subject = "mailer_notifier.security_notification.group_marked_approval_required_subject"
    notify_admins(self, subject, 'agent_group_restricted_changed', changed_attributes, {to_emails: leader_emails, group_name: name})
  end

  # rubocop:disable Style/RedundantSelf
  def cancel_prod_approvals
    pending_approval = approval_module_mappings.requested
    return unless ((@model_changes.include?(:approval_required) && !approval_required?) || (@model_changes.include?(:restricted) && !restricted?)) && pending_approval.present?
    self.update_column(:approval_required, false) if @model_changes.include?(:restricted) && !restricted?
    SidekiqWorker.enqueue(ProcessPendingApprovals, {group_id: id})
  end
  # rubocop:enable Style/RedundantSelf

  def destroy_prod_approvals
    return unless Account.current.secret_groups_enabled? && agent_group?
    pending_approvals = approval_module_mappings
    return unless pending_approvals.present?
    pending_approvals.map(&:destroy)
  end

  def restricted_group_delete_notification
    agents_to_notify = (@leaders.map(&:email) + account.admin_task_agents.map(&:email)).uniq
    changed_attributes = { performed_by: User.current,
                          action_key: 'restricted_group_delete_info',
                          group_name: name,
                          account_name: account.name,
                          account_url: account.portal_url_for_agents }
    subject = "mailer_notifier.security_notification.restricted_group_delete_subject"
    notify_admins(nil, subject, 'agent_group_restricted_delete', changed_attributes, {to_emails: agents_to_notify})
  end

  def push_to_central_v2(params = collect_properties_v2)
    # need to add central_associations to destroy group central push to get workspace info
    params[:associations] = blueprint.render_as_hash(self, view: :central_associations) if params[:central_operation] == :destroy
    super(params)
  end

  def set_workspace_id
    self.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end

  def set_global_ws_id
    self.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def set_business_function
    self.business_function = Group::BUSINESS_FUNCTION_VALUES[:it].downcase
  end

  def config_module_type
    :AgentGroupConfiguration
  end

  def allow_restricted_groups_notification?
    (account.cloned_account? && account.cloned_instance.completed?) || !account.cloned_account?
  end

  def fetch_agent_from_round_robin
    current_agent_id = get_others_redis_rpoplpush(round_robin_key, round_robin_key)
    account.agents.find_by(user_id: current_agent_id) if current_agent_id
  end
end
