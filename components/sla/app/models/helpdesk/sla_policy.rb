class Helpdesk::SlaPolicy < ApplicationRecord
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  ESCALATION_LEVELS = [
    [:level1, 1],
    [:level2, 2],
    [:level3, 3],
    [:level4, 4]
  ]
  API_INDEX_KEY_MAPPING = { time: :escalation_time, agents_id: :agent_ids, ag_list: :group_ids }
  include BaseLevelAgreement
  default_scope -> { where(policy_type: BaseLevelAgreement::POLICY_TYPE_SLA) }
  concerned_with :central_v2_methods
  include ::Helpdesk::SlaPolicy::CentralV2Methods
  has_many :sla_details , class_name: "Helpdesk::SlaDetail", dependent: :destroy, inverse_of: :sla_policy
  before_save :sla_detail_changes
  validate :validate_name_uniqueness, on: [:create, :update]

  central_publishable central_target: :sla_policy, blueprint: SlaPolicyBlueprint

  enum parent_entity: Sla::PolicyConstants::PARENT_ENTITY

  acts_as_list scope: [:account_id, :policy_type, :parent_entity, :workspace_id]

  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :sla_policies
  # has_many :workspace_shared_settings, class_name: 'WorkspaceSharedSetting', as: :setting, dependent: :destroy

  accepts_nested_attributes_for :sla_details
  attr_accessor :frontend_positions
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  ESCALATION_TIME = [
    [ :b_oneweek, 'sla_policy.before_oneweek', -605700],
    [ :b_threeday, 'sla_policy.before_threeday', -260100],
    [ :b_twoday, 'sla_policy.before_twoday', -173700],
    [ :b_day, 'sla_policy.before_day', -87300],
    [ :b_twelve, 'sla_policy.before_twelve', -44100],
    [ :b_eight, 'sla_policy.before_eight', -29700],
    [ :b_four, 'sla_policy.before_four', -15300],
    [ :b_two, 'sla_policy.before_two', -8100],
    [ :b_one,    'sla_policy.before_one',  -4500 ], 
    [ :b_half,    'sla_policy.before_half', -2700 ], 
    [ :immediately,    'immediately',  0 ], 
    [ :half,    'after_half',  1800 ], 
    [ :one,      'after_one',      3600 ], 
    [ :two,      'after_two',      7200 ], 
    [ :four,     'after_four',     14400 ], 
    [ :eight,    'after_eight',     28800 ], 
    [ :twelve,   'after_twelve',    43200 ], 
    [ :day,      'after_day',      86400 ],
    [ :twoday,   'after_twoday',     172800 ], 
    [ :threeday, 'after_threeday',     259200 ],
    [ :oneweek, 'after_oneweek',     604800 ],
    [ :twoweek, 'after_twoweek',     1209600 ],
    [ :onemonth, 'after_onemonth',   2592000 ]
  ].deep_freeze

  ESCALATION_TIME_OPTIONS = ESCALATION_TIME.map { |i| [i[1], i[2]] }
  ESCALATION_TIME_NAMES_BY_KEY = Hash[ESCALATION_TIME.map { |i| [i[2], i[1]] }]

  PREMIUM_TIME = [ 
    ['premium_sla_times.after_five_minutes',300], 
    ['premium_sla_times.after_ten_minutes',600], 
    ['premium_sla_times.after_fifteen_minutes', 900] 
  ].deep_freeze

  alias_attribute :title, :name

  def self.escalation_time_options
    ESCALATION_TIME.map { |i| [translate(i[1]), i[2]] }
  end

  def self.escalation_time_names_by_key
    Hash[ESCALATION_TIME.map { |i| [i[2], translate(i[1])] }]
  end

  def sla_detail_changes
    @central_changes ||= {}
    @central_changes[:sla_detail_changes] ||= {}
    sla_details.each do |sla_detail|
      @central_changes[:sla_detail_changes][sla_detail.priority] = sla_detail.changes.except('account_id', 'name', 'priority') unless sla_detail.changes.blank?
    end
  end

  def self.premium_time
    PREMIUM_TIME.map { |i| [translate(i[0]), i[1]] }
  end

  def self.escalation_premium_time_options
    (escalation_time_options + premium_time).sort{|a, b| a[1] <=> b[1] } 
  end

  def self.translate str
    I18n.t str
  end

  def self.ticket_default
    default_policy
  end

  def self.change_default
    default_policy(:change)
  end

  def self.problem_default
    default_policy(:problem)
  end

  def self.default_policy(mod = :ticket)
    send(mod).default.first
  end

  ESCALATION_PREMIUM_TIME_OPTIONS = (ESCALATION_TIME_OPTIONS + PREMIUM_TIME).sort{|a, b|
                                                                      a[1] <=> b[1] } 

  ESCALATION_TYPES = [:resolution, :response]

  def escalate_response_overdue(ticket)
    unless escalation_enabled?(ticket) && escalations.key?(:response) && !escalations[:response].empty?
      ticket.update_sla_values("fr_escalated", true) if ticket.frDueBy.to_fs(:db) <= Time.zone.now.to_fs(:db)
      return
    end

    response_escalation = escalations[:response]["1"]
    if response_escalation &&
        escalate_to_agents(ticket, response_escalation, 
          EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, :frDueBy)
      Rails.logger.info "First response escalated to agents for ticket #{ticket.id} and account #{Account.current.id}" if Account.current.csk_l2_logs?
      ticket.update_sla_values("fr_escalated", true)
    end
  end

  def collect_model_changes_v2
    super()
    @central_changes = @central_changes.slice!(:account_id, :created_at, :updated_at, :id)
    @central_changes.deep_symbolize_keys!
    @central_changes[:position] = frontend_positions if @central_changes.key?(:position) && frontend_positions.present? # position from ui perspective
  end

  def api_escalations_response(level_val, level_val_hash)
    level_val.each do |prop_key, prop_val|
      if prop_key.to_sym == :time
        level_val_hash[:escalation_when] = ESCALATION_TIME_NAMES_BY_KEY[prop_val].scan(/before|after|immediately/).first
        level_val_hash[API_INDEX_KEY_MAPPING[prop_key.to_sym]] = prop_val.to_i.abs
      else
        level_val_hash[API_INDEX_KEY_MAPPING[prop_key.to_sym]] = prop_val
      end
    end
  end

  def standardize_escalations(sp_escalations)
    return unless sp_escalations
    sp_escalations.each_pair do |_k, v|
      next if v.blank?
      if v.key?(:time)
        standardize_inner_escalations(v)
      else
        standardize_escalations(v)
      end
    end
  end

  def escalate_resolution_overdue(ticket)
    unless escalation_enabled?(ticket) && escalations.key?(:resolution) && !escalations[:resolution].empty?
      ticket.update_sla_values('isescalated', true, ESCALATION_LEVELS_MAX) if ticket.due_by.to_fs(:db) <= Time.zone.now.to_fs(:db)
      return
    end
    update_escalation_level_of_ticket_and_notify_listeners(ticket)
    ticket.update_sla_values('isescalated', true) if ticket.escalation_level == ESCALATION_LEVELS_MAX && !ticket.isescalated
  end

  def cond_v2?
    conditions.present? && (conditions.key?(:all) || conditions.key?(:any))
  end

  def self.fetch_index_sla_policies(mod = :ticket)
    index_sla_policies = Workspace.current.items_by_workspace('sla_policies', conditions: { parent_entity: mod }, order: { is_default: :asc, position: :asc })
    index_sla_policies.each do |_workspace, items|
     items.sort_by! { |df| [df.active ? 0 : 1] }
    end
  end

  private

  def standardize_inner_escalations(val)
    val[:time] = val[:time].to_i
    return unless ticket? # in ticket only, we need to standardize agents_id and ag_list, other places it is already array. should handle when we move ticket to v2.
    val[:agents_id] = val[:agents_id].first.split(',').map(&:to_i) if val.key?(:agents_id) && val[:agents_id].present?
    val[:ag_list] = val[:ag_list].first.split(',').map(&:to_i) if val.key?(:ag_list) && val[:ag_list].present?
  end

  def update_escalation_level_of_ticket_and_notify_listeners(ticket)
    (get_current_ticket_escalation_level(ticket)..ESCALATION_LEVELS_MAX).each do |escalation_level|
      resolution_escalation = escalations[:resolution][escalation_level.to_s]
      unless resolution_escalation
        ticket.update_sla_values('isescalated', true, ESCALATION_LEVELS_MAX)
        break
      end

      if resolution_escalation && escalate_to_agents(ticket, resolution_escalation,
                                                     EmailNotification::RESOLUTION_TIME_SLA_VIOLATION, :due_by)
        Rails.logger.info "Resolution escalated to agents for ticket #{ticket.id} and level #{escalation_level} and account #{Account.current.id}" if Account.current.csk_l2_logs?
        ticket.schema_less_ticket.update(escalation_level: escalation_level)
      else
        break
      end
    end
  end

  def get_current_ticket_escalation_level(ticket)
    ((ticket.escalation_level || 0) + 1)
  end

  def send_email_to_agents(agents, escalation, type, ticket)
    notify_time = calculate_escalation_time(escalation)
    SlaNotifier.send_email(ticket, agents, type, notify_time)
  end

  def config_module_type
    "#{parent_entity.capitalize}SlaPolicyConfiguration".to_sym
  end

  def uniq_item_name?(module_name)
    Sharding.run_on_replica { Workspace.bound_identifier.safe_send(module_name).where(parent_entity: parent_entity).where.not(id: id).exists?(name: name.strip) }
  end

  def api_name_scoper
    Account.current.sla_policies.where(workspace_id: workspace_id, parent_entity: parent_entity)
  end

  def check_limit
    # sla limit checks for special account
    sla_limit_key = Itil::RedisKeys::SLA_LIMIT % {account_id: Account.current.id}
    sla_limit = $redis_others.get(sla_limit_key)&.to_i
    return if Workspace.current.sla_policies.where(parent_entity: parent_entity).count <= (sla_limit || MAX_LIMIT) # Both Global and local sla policies is considered here
    errors.add(:base, I18n.t(:'maximum_limit_msg', mod: I18n.t('sla_policy.human_name')))
    throw(:abort)
  end
end
