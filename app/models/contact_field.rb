class ContactField < ApplicationRecord

  self.primary_key = :id

  include Cache::Memcache::ContactField
  include ::SupportPortalCacheUpdation
  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  # serialize :field_options #commenting to avoid unnecessary update query

  belongs_to_account

  attr_accessor :skip_clear_cache

  before_save   :set_portal_edit
  before_create :populate_label
  after_commit :clear_contact_choices_from_cache, if: -> { field_type == :custom_dropdown }
  after_commit :clear_contact_fields_cache, unless: :skip_clear_cache?
  after_commit :clear_memoized_cache, unless: :skip_clear_cache?
  belongs_to :user_field_group, class_name: 'UserFieldGroup'

  validates_uniqueness_of :name, scope: [:account_id, :contact_form_id]
  central_publishable central_target: :contact_field, blueprint: ContactFieldBlueprint
  validate :check_field_limit, on: :create, unless: :default_field?
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  scope :customer_visible, -> { where(visible_in_portal: true) }
  scope :agent_visible, -> { where(visible_in_agent_portal: true) }
  scope :customer_editable, -> { where(editable_in_portal: true) }
  scope :agent_editable, -> { where(editable_in_agent_portal: true) }

  xss_sanitize only: [:name, :label, :label_in_portal], plain_sanitizer: [:name], html_amp_sanitize: [:label, :label_in_portal]

  alias_attribute :title, :label

  #modified the constants directly for ITIL in order to avoid modifying constants which depends on this
  DEFAULT_FIELD_PROPS = {
    default_first_name: { type: 1, dom_type: :text, label: 'user.first_name' },
    default_last_name: { type: 99, dom_type: :text, label: 'user.last_name' },
    default_job_title: { type: 2, dom_type: :text, label: 'user.title' },
    default_email: { type: 3, dom_type: :email, label: 'user.email' },
    default_phone: { type: 4, dom_type: :phone_number, label: 'user.work_phone' },
    default_mobile: { type: 5, dom_type: :phone_number, label: 'user.mobile_phone' },
    default_twitter_id: { type: 6, dom_type: :text, label: 'user.twitter_id' },
    default_department: { type: 7, dom_type: :text, label: 'user.department' },
    default_department_head: { type: 8, dom_type: :checkbox, label: 'contacts.role.info' },
    default_change_department_head: { type: 102, dom_type: :checkbox, label: 'contacts.filter_changes_by_department' },
    default_reporting_manager: { type: 98, dom_type: :text, label: 'user.reporting_manager'},
    default_address: { type: 9, dom_type: :paragraph, label: 'user.address' },
    default_time_zone: { type: 10, dom_type: :dropdown, label: 'account.time_zone' },
    default_time_format: { type: 97, dom_type: :dropdown, label: 'account.time_format.label' },
    default_language: { type: 11, dom_type: :dropdown, label: 'account.language' },
    default_location_id: { type: 100, dom_type: :dropdown, label: 'user.location' },
    default_tag_names: { type: 12, dom_type: :text, label: 'tag.title' },
    default_description: { type: 13, dom_type: :paragraph, label: 'user.back_info', dom_placeholder: 'contacts.form_placeholder.description' },
    default_vip_user: { type: 101, dom_type: :checkbox, label: 'user.vip_user' },
    default_ticket_workspace_head: { type: 103, dom_type: :checkbox, label: 'contacts.filter_tickets_by_workspace' }
  }

  FIELD_GROUPS_ENUM = { agent_and_requester: 1, agent_only: 2, requester_only: 3}

  CUSTOM_FIELDS_SUPPORTED = [ :custom_text, :custom_paragraph, :custom_checkbox, :custom_number,
                              :custom_dropdown, :custom_phone_number, :custom_url, :custom_date, :custom_decimal]

  DB_COLUMNS = {
    varchar_255: { column_name: "cf_str",      column_limits: 70 },
    integer_11:  { column_name: "cf_int",      column_limits: 20 },
    date_time:   { column_name: "cf_date",     column_limits: 20 },
    tiny_int_1:  { column_name: "cf_boolean",  column_limits: 10 },
    text:        { column_name: "cf_text",     column_limits: 15 },
    decimal:     { column_name: 'cf_decimal',  column_limits: 10 },
    tiny_text_255: { column_name: 'cf_tiny_text', column_limits: 100 }
  }

  CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_decimal] = { type: 1010, dom_type: :decimal, db_column_type: :decimal }

  CUSTOM_FIELD_PROPS = {
    custom_text: { type: 1001, dom_type: :text, db_column_type: :tiny_text_255 },
    custom_phone_number: { type: 1002, dom_type: :phone_number, db_column_type: :tiny_text_255 },
    custom_dropdown: { type: 1003, dom_type: :dropdown_blank, db_column_type: :varchar_255 },
    custom_number: { type: 1004, dom_type: :number, db_column_type: :integer_11 },
    custom_checkbox: { type: 1006, dom_type: :checkbox, db_column_type: :tiny_int_1 },
    custom_date: { type: 1007, dom_type: :date, db_column_type: :date_time },
    custom_paragraph: { type: 1008, dom_type: :paragraph, db_column_type: :text },
    custom_url: { type: 1009, dom_type: :url, db_column_type: :text },
    custom_decimal: { type: 1010, dom_type: :decimal, db_column_type: :decimal }
  }

  BLOB_COLUMN_FIELD_TYPES = [1001, 1002]

  inherits_custom_field form_class: 'ContactForm', form_id: :contact_form_id,
                        custom_form_method: :default_contact_form,
                        field_data_class: 'ContactFieldData',
                        field_choices_class: 'ContactFieldChoice'

  # after_commit :clear_contact_fields_cache # Clearing cache in ContactFieldsController#update action
  # Can't clear cache on every ContactField or ContactFieldChoices save

  CUSTOM_FIELD_TYPE_KEYS_BY_TOKEN = Hash[CustomFields::Constants::CUSTOM_FIELD_PROPS.map do |i|
      [i[0], i[1][:type]]
  end]

  CUSTOM_FIELD_TYPE_TOKEN_BY_KEYS = Hash[CustomFields::Constants::CUSTOM_FIELD_PROPS.map do |i|
      [i[1][:type], i[0]]
  end]

  CENTRAL_FIELDS = %i(name column_name field_type label deleted user_field_group_id updated_at).freeze

  def default_contact_form
    (Account.current || account).contact_form
  end

  def set_portal_edit
    self.editable_in_portal = false unless visible_in_portal
    self
  end

  def populate_label
    self.label = name.titleize if label.blank?
    self.label_in_portal = label if label_in_portal.blank?
  end

  def label
    value = fetch_itil_related_label
      self.default_field? ? (value ? value : I18n.t("#{self.default_field_label}")) : read_attribute(:label)
  end

  def label_in_portal
    value = fetch_itil_related_label
      self.default_field? ? (value ? value : I18n.t("#{self.default_field_label}")) : read_attribute(:label_in_portal)
  end

  def field_options=(value = nil)
    field_options = value
  end

  def msp_enabled?
    defined?(@is_msp) ? @is_msp : @is_msp = (Account.current || account).features_included?(:msp_plugin)
  end

  def fetch_itil_related_label
    return I18n.t('user.department_msp') if msp_enabled? && self.field_type.eql?(:default_department)
    return I18n.t('itil.requesters.form.role_info_msp') if msp_enabled? && self.field_type.eql?(:default_department_head)
    return I18n.t('contacts.filter_changes_by_department_msp') if msp_enabled? && field_type.eql?(:default_change_department_head)
    return I18n.t('contacts.filter_tickets_by_workspace') if field_type.eql?(:default_ticket_workspace_head)
  end

  def freshid_field?
    name.in?(ContactForm::freshid_fields_constant)
  end

  def self.as_blueprint(view: :support)
    ContactFieldBlueprint.render_as_json(where(nil), view: view)
  end

  def check_field_limit
    return true unless perform_validation_for_esm_sb?
    similar_form_fields = custom_form.all_fields.where(field_type: similar_field_types)
    used_columns  = similar_form_fields.collect(&:column_name)
    total_columns = all_suitable_columns
    available_columns = total_columns - used_columns
    if available_columns.empty?
      errors.add(:base, ("#{I18n.t("flash.cf.create.failure")} #{I18n.t("flash.cf.count_exceeded.generic")}"))
      return
    end
    self.column_name = available_columns.first
  end

  def push_to_central_v2?
    return false if default_field?
    destroyed? || (model_changes.keys.map(&:to_sym) & CENTRAL_FIELDS).present?
  end

  def perform_validation_for_esm_sb?
    Account.current.is_sandbox? && Workspace.multi_workspace_mode? && column_name.blank?
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def trigger_sb_post_delete_callbacks
    trigger_sb_central_changes
  end

  def trigger_sb_post_create_callbacks
  end

  def trigger_sb_post_update_callbacks
  end

  def config_module_type
    :UserFieldConfiguration
  end

  def im_required
    (field_type == :custom_dropdown) ? true : false
  end

  def clear_memoized_cache
    contact_form = Account.current.contact_form
    return unless contact_form
    # TODO: memoized value is retained even on reload. Need to check memoist gem
    contact_form.instance_variable_set(:@contact_fields, nil)
    contact_form.instance_variable_set(:@cf_aliases, nil)
    contact_form.instance_variable_set(:@all_contact_fields, nil)
    contact_form.instance_variable_set(:@blob_fields, nil)
    if contact_form.respond_to?(:clear_preloaded_contact_fields, true)
      contact_form.send(:clear_preloaded_contact_fields)
    else
      contact_form.instance_variable_set(:@contact_fields_from_cache, nil)
    end
  end

  def date_field?
    type.eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type])
  end

  def field_labels(field)
    WorkspaceStrategies::Helpers::Contact.fetch('field_labels', field)
  end

  private

  def format_api_name
    default_field? ? trim_api_name(name, length: 50) : self.class.api_name_formator(trim_api_name(label, length: 50))
  end

  def skip_clear_cache?
    !!skip_clear_cache
  end
end
