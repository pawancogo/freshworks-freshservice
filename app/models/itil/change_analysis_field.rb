class Itil::ChangeAnalysisField < Itil::CustomFormField

  include Itil::ChangeFieldMethods
  include DataVersion::Model

  central_publishable central_target: :change_analysis_field, blueprint: Itil::CustomFormFieldBlueprint

  xss_sanitize only: [:name, :label, :description], plain_sanitizer: [:name, :label, :description]

  scope :change_planning_fields, -> { where(type: "Itil::ChangeAnalysisField").order(:id) }

  scope :workspace_fields, -> (workspace_id = Workspace.primary_workspace_display_id) do
    joins(:ws_field_mappings).where('itil_custom_form_field_ws_mapping.workspace_id' => workspace_id).order('itil_custom_form_fields.id')
  end

  validates :label, uniqueness: { scope: [:account_id, :type, :workspace_id] }

  validate :check_limit, on: :create, unless: :is_default_field?

  FIELD_LIMIT = 5
  # EXTENDED_LIMIT = 15
  FIELD_CLASS = {default_change_reason: {type: :default, dom_type: "html_paragraph", form_field: "change_reason"},
                 default_change_impact: {type: :default, dom_type: "html_paragraph", form_field: "change_impact"},
                 default_change_plan: {type: :default, dom_type: "html_paragraph", form_field: "change_plan"},
                 default_backout_plan: {type: :default, dom_type: "html_paragraph", form_field: "backout_plan"},
                 planning_field: {type: :custom, dom_type: "html_paragraph"}
  }

  PLANNING_FIELDS = FIELD_CLASS.keys.map(&:to_s)

  WORKSPACE_FIELD_CACHE_KEYS = %i(change_planning_fields)
  WORKSPACE_FIELD_INSTANCE_VARIABLES = %w(@cached_change_planning_fields)

  PLANNING_FIELD_COLUMNS = (1..FIELD_LIMIT).collect { |n| "plan_text_#{"%02d" % n}" }.freeze
  GLOBAL_PLANNING_FIELD_COLUMNS = PLANNING_FIELD_COLUMNS.map { |field| "gf_#{field}" }.freeze

  def default_fields
    FIELD_CLASS
  end

  def label
    return read_attribute(:label) if Thread.current[:sandbox_data_migration] || Thread.current[:account_clone]
    if field_options&.dig(:meta, :name_changed)
      read_attribute(:label)
    else
      I18n.t("itil.change.fields.#{name}", default: read_attribute(:label))
    end
  end

  def field_options=(options)
    options['meta']['name_changed'] = true if is_default_field? && Itil::ChangeConstants::ANALYSIS_FIELD_LABELS[name&.to_sym] != self[:label]
    write_attribute(:field_options, options.to_json) if options.present?
  end

  def clear_cache
    clear_change_planning_fields_cache
  end

  def is_default_field?
    (FIELD_CLASS[field_type.to_sym][:type] === :default)
  end

  def set_column_name
    field_list = global_field? ? GLOBAL_PLANNING_FIELD_COLUMNS : PLANNING_FIELD_COLUMNS
    compute_next_prefix_col(field_list)
  end

  def cust_field?
    field_type.eql?("planning_field")
  end

  def get_label_name(field,module_type)
    field.label
  end

  def lock_field_id
    is_default_field? ? Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[name.to_sym] : id
  end

  def schedule_field_reset_job
    SidekiqWorker.enqueue(UpdateAnalysisFieldValue, { custom_field_id: id, account_id: account_id, workspace_id: workspace_id })
  end

  def self.trigger_post_signup_callbacks
    send(:push_fields_to_central)
  end

  def module_name
    :change_custom_planning
  end

  private

  def check_limit
    chn_planning_fields = Account.current.change_planning_fields
    custom_field_count = chn_planning_fields.select { |field| !field.is_default_field? && field.workspace_id.eql?(Workspace.current.display_id) }.length
    self.errors.add(:base, I18n.t('itil.field_templates.planning_limit_err')) if custom_field_count > FIELD_LIMIT

    # if we need to increase custom planning field count, we need to enable this
    # can_increase = BaseRedis.key_exists?(Redis::RedisKeys.key(:increase_chn_plan_field, self.account_id))
    # custom_field_count = Account.current.change_planning_fields.select{|f| !f.is_default_field?}.count
    # if (!can_increase && custom_field_count > FIELD_LIMIT)  || (can_increase && custom_field_count > EXTENDED_LIMIT)
    #   self.errors.add(:base, I18n.t('itil.field_templates.planning_limit_err')) if custom_field_count > FIELD_LIMIT
    # end
  end

  def self.push_fields_to_central
    change_planning_fields.select(&:is_default_field?).each do |field|
      begin
        AccountSignup::FixturesHelper.push_to_central(:change_planning_field, field)
      rescue => e
        AccountSignup::FixturesHelper.log_push_error(:change_planning_field, field, e)
      end
    end
  end
end
