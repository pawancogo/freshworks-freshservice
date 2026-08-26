class Itil::Status < ApplicationRecord

  include Cache::Memcache::Itil::ItilStatus
  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include RedisDisplayId::Enabler
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::ChoiceHelper
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  include IdGeneratorConcern

  BEGIN_CHOICE_ID = {'Itil::ProblemField' => 3, 'Itil::ChangeField' => 6, 'Itil::ReleaseField' => 5 }

  NON_CUSTOMIZABLE_SLA_STATUS_BY_FIELD_TYPE = {
    'Itil::ChangeField' => Itil::ChangeConstants::NON_CUSTOMIZABLE_SLA_STATUS,
    'Itil::ProblemField' => Itil::ProblemConstants::NON_CUSTOMIZABLE_SLA_STATUS
  }.freeze

  SLA_TIMER = {
    off: 0,
    on: 1
  }.freeze

  self.table_name = "itil_statuses"

  belongs_to_account
  belongs_to :itil_custom_field, class_name: "Itil::CustomFormField", foreign_key: :custom_field_id,
    inverse_of: :itil_statuses

  enum sla_timer: SLA_TIMER, _prefix: true

  enable_redis_display_id key_proc: nil, column: :status_id
  central_publishable central_target: :status, blueprint: Itil::StatusBlueprint

  id_generator_options(
    table: 'formserv_field_choice_id_generator',
    mode: :choice,
    redis_key_proc: -> (record) { "#{Redis::RedisKeys.key(:"#{record.custom_field_type.demodulize.downcase}_display_id", Account.current.id)}" },
    display_id_column: :status_id,
    enabled: ->(_record) { Account.current.itil_field_id_generator_enabled? }
  )

  validates_length_of :name, in: 1..50
  validates_presence_of :name, message: I18n.t('status_name_validate_presence_msg')
  validates_uniqueness_of :name, scope: [:account_id, :custom_field_type], 
    message: I18n.t('status_name_validate_uniqueness_msg'), case_sensitive: false
  validate :validate_sla_timer, if: -> { account.change_sla_policy_enabled? || account.problem_sla_policy_enabled? }

  scope :visible, -> { where(deleted: false) }
  scope :problem_statuses, -> { where(custom_field_type: 'Itil::ProblemField').order(:position) }
  scope :change_statuses, -> { where(custom_field_type: 'Itil::ChangeField').order(:position) }
  scope :release_statuses, -> { where(custom_field_type: 'Itil::ReleaseField').order(:position) }

  skip_callback :create, :before, :add_to_list_bottom, raise: false

  before_validation :set_custom_field_type, on: :create
  before_save :update_parent
  before_destroy :update_parent

  after_commit :clear_itil_statuses_cache
  xss_sanitize only: [:name], plain_sanitizer: [:name]
  alias_attribute :title, :name
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  handle_sandbox_operation parent_module: 'itil/custom_form_field', parent_column: :custom_field_id
  after_commit :update_sla_module, on: [:update]

  include FsRabbitMq::Publisher

  def self.translate_status_name(mod, status, status_hash, custom_status_translate = true, unescape_html = false)
    if Account.current.change_fields_rename? && mod.eql?('change')
      translate_status_name_for_change_fields_rename_flag(status, status_hash, unescape_html)
    else
      if status.is_default
        I18n.t("itil.#{mod}.status.#{status_hash[status.status_id]}")
      else
        return unescape_html ? CustomTranslate.unescaped_label(status.name) : CustomTranslate.label(status.name) if custom_status_translate
        unescape_html ? CGI.unescapeHTML(status.name) : status.name
      end
    end
  end

  def self.translate_status_name_for_change_fields_rename_flag(status, status_hash, unescape_html = false)
    translated_label = I18n.t("itil.change.status.#{status_hash[status.status_id]}")
    if translated_label.eql?(status.name)
      translated_label
    else
      unescape_html ? CGI.unescapeHTML(RailsFullSanitizer.sanitize(status.name)) : RailsFullSanitizer.sanitize(status.name)
    end
  end

  def self.status_names_by_key(account,mod)
    Hash[itil_status_names_from_cache(account,mod)]
  end

  def self.status_id_by_key(account, mod, unescape_html = false)
    itil_status_names_as_hash_from_cache(account, mod, nil, unescape_html)
  end

  def self.status_api_names_by_id(account, mod)
    itil_status_api_names_as_hash_from_cache(account, mod)
  end

  def self.statuses_list(account, mod)
    account.send("#{mod}_statuses").visible.map {|st| 
      [translate_status_name(mod, st, Itil.const_get("#{mod.titleize}Constants")::DEFAULT_STATUSES), st.status_id]
    }
  end

  def self.fetch_itil_statuses(account, mod, item=nil)
    statuses = itil_status_names_from_cache(account, mod).collect { |c|  [CGI::escapeHTML(c[0]), c[1]] }
    if item
      status = item.send("#{mod}_status")
      statuses << [translate_status_name(mod, status, Itil.const_get("#{mod.titleize}Constants")::DEFAULT_STATUSES), status.status_id] if status && status.deleted
    end
    statuses
  end

  def self.unresolved_statuses(account,mod)
    status_ids = fetch_itil_statuses(account,mod).map(&:last)
    status_ids.reject{|id| Itil.const_get("#{mod.camelize}Constants")::RESOLVED_STATUSES.include?(id)}
  end

  def self.status_id_by_sla_timer
    sla_timer_hash = { on: [], off: [] }
    select(:sla_timer, :status_id).each { |s| sla_timer_hash[s.sla_timer.to_sym] << s.status_id }
    sla_timer_hash
  end

  # enum patch - during serializer we need to send integer instead of string value which cannot be stored in db.
  def serializable_hash(options = nil)
    hash = super(options)
    hash['sla_timer'] = self.class.sla_timers[hash['sla_timer']] if hash['sla_timer']
    hash
  end

  def update_sla_module
    return if custom_field_type.eql?('Itil::ReleaseField') || (custom_field_type.eql?('Itil::ChangeField') && !account.change_sla_policy_enabled?) || (custom_field_type.eql?('Itil::ProblemField') && !account.problem_sla_policy_enabled?)
    SidekiqWorker.enqueue(Itil::StatusSlaTimerUpdate, { id: id }) if previous_changes.include?(:sla_timer) && !deleted?
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  [:added, :modified, :deleted].each do |operation|
    define_method "trigger_sb_post_#{operation}" do
      trigger_sb_central_changes
      clear_itil_statuses_cache
    end
  end

  class << self
    include Cache::Memcache::Itil::ItilStatus
  end

  def parse_model_changes(_changes)
    if _changes.has_key?(:custom_field_id)
      _changes[:field_id] = _changes.delete(:custom_field_id)
    end
    if _changes.has_key?(:custom_field_type)
      _changes[:field_type] = _changes.delete(:custom_field_type)
    end
    if _changes.has_key?(:is_default)
      _changes[:default] = _changes.delete(:is_default)
    end
    _changes
  end

  def im_visibility
    false
  end

  def im_parent
    itil_custom_field
  end
  alias_method :im_dependency_root, :im_parent

  private

  def validate_sla_timer
    return if (new_record? && is_default) || !sla_timer_changed? # not to validate on default seeding and sla_timer is not changed when update.
    # add error if sla_timer is edited but not change|problem status and if change|problem_status -> edited non customizable sla_status
    errors.add(:sla_timer, message: :invalid) unless NON_CUSTOMIZABLE_SLA_STATUS_BY_FIELD_TYPE[custom_field_type]&.exclude?(status_id)
  end

  def clear_itil_statuses_cache
    if previous_changes.present? || destroyed?
      type = custom_field_type.demodulize.underscore.split('_').first
      clear_status_cache(type, self.account_id)
      account.safe_send("clear_#{type}_status_id_by_sla_timer_cache") if type.in?(%w[change problem].freeze) && (id_previously_changed? || previous_changes.include?(:sla_timer) || destroyed?)
    end
  end

  def set_custom_field_type
    self.custom_field_type = self.itil_custom_field.type
  end

  # need to update parent before commit
  def update_parent
    # update only on change and ignore position only updates
    if (changed? && (changes.length > 1 || !position_changed? )) || destroyed?
      itil_custom_field.changed_for_audit = true
    end
  end

  def assign_display_id(args)
    args[:key_proc] = Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:"#{custom_field_type.demodulize.downcase}_display_id", Account.current.id)}" }
    super(args)
  end

  def get_max_display_id(column)
    (self.class.where(custom_field_type: custom_field_type, is_default: false).maximum(column) || BEGIN_CHOICE_ID[custom_field_type]) + 1
  end

  def config_module_type
    "#{custom_field_type.demodulize}StatusConfiguration"
  end

  def api_name_scoper
    Itil::Status.where(account_id: Account.current.id, custom_field_type: custom_field_type)
  end

  def update_association_es?
    ::Itil::Search::Status.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= ::Itil::Search::Status.fetch_custom_write_params(self)
  end
end
