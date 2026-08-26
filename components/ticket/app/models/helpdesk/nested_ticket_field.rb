class Helpdesk::NestedTicketField < ApplicationRecord
  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include ::Ticket::TicketField::Memcache
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  self.primary_key = :id
  self.table_name =  :helpdesk_nested_ticket_fields

  scope :nested_ticket_fields, -> { where(deleted: false).includes(:flexifield_def_entry) }
  scope :active_nested_ticket_fields, -> { where(deleted: false, state: Helpdesk::TicketField::FIELD_STATES[:active]).includes(:flexifield_def_entry) }

  belongs_to_account
  belongs_to :ticket_field, class_name: 'Helpdesk::TicketField'
  belongs_to :flexifield_def_entry, :dependent => :destroy
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id


  validates_presence_of :name
  validates_length_of :name, :label, :label_in_portal, maximum: ApiConstants::MAX_LENGTH_STRING
  handle_record_not_unique(index: 'index_helpdesk_nested_tf_on_acc_id_and_ws_and_name', message: { name: :taken })
  validate :check_field_limit, on: :create, :unless => :is_default_field?

  before_validation :strip_label

  before_save :populate_label
  xss_sanitize :only => [:name,:label,:description], :plain_sanitizer => [:name,:label,:description]

  central_publishable central_target: :nested_ticket_field, blueprint: ::Ticket::NestedTicketFieldBlueprint

  include Itil::FactoryReports::SchemaChangePublisher
  include ::InstanceManagementConcerns::SandboxConcern
  include Itil::FieldLabelHelper

  alias_attribute :title, :label

  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  handle_sandbox_operation parent_module: 'helpdesk/ticket_field', parent_column: :ticket_field_id

  ITIL_CATEGORY_LEVELS = [:sub_category, :item_category]

  def dom_type
  	"dropdown_blank"
  end

  def field_name
  	name
  end

  def tfs_field_name
    default? ? name : ::Ticket::ApiTicketHelper.display_name(name)
  end

  def field_display_name
    is_default_field? ? name : name.split('_')[0..-2].join('_')
  end

  def is_default_field?
    Helpdesk::NestedTicketField::ITIL_CATEGORY_LEVELS.include?(self.name.to_sym)
  end
  alias_method :default?, :is_default_field?
  alias_method :default_field?, :is_default_field?

  def custom_translatable?
    !default?
  end

  def field_type
    is_default_field? ? "category_child" : "nested_child" 
  end

  def dropdown_selected(dropdown_values, selected_value)
      selected_value = dropdown_values.select { |i| i[1] == selected_value }.first
      (selected_value && !selected_value[0].blank?) ?  selected_value[0] : ""
  end

  def populate_label
  	self.label = name.titleize if label.blank?
  	self.label_in_portal = label if label_in_portal.blank?
  end

  def check_field_limit
    field_hash = {}
    if workspace.try(:global_workspace?)
      tkt_used_col_list = Account.current.all_ticket_fields.where(["workspace_id = ? AND field_type IN (?)", workspace_id, Import::CustomField::DROPDOWN_TYPES]).map(&:prefered_ff_col)
      nested_used_col_list = Account.current.nested_ticket_fields.where(workspace_id: workspace_id).map(&:prefered_ff_col)
      used_col_list = tkt_used_col_list | nested_used_col_list
      errors.add(:base, I18n.t('itil.field_templates.limit_reached')) if used_col_list.size >= Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_dropdown]
      self[:prefered_ff_col] = (Import::CustomField::GLOBAL_FIELD_COLUMNS[:custom_dropdown] - used_col_list).first
    else
      total_columns = Import::CustomField::FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS[:dropdown]
      col_name = (total_columns - used_columns(field_hash)).first
      errors.add(:base, field_hash[:deleted] ? I18n.t('itil.field_templates.shortly_available') :
                                        I18n.t('itil.field_templates.limit_reached')) if col_name.blank?
      flexifield_def_entry.flexifield_name = col_name
    end
  end

  def used_columns(field_hash)
    where_cond, join_type = where_cond_join_type_for_field_limits
    joins_cond = "#{join_type} JOIN flexifield_def_entries AS ff ON ff.account_id = helpdesk_ticket_fields.account_id AND ff.id = helpdesk_ticket_fields.flexifield_def_entry_id"
    Workspace.current.all_ticket_fields.includes(:nested_ticket_fields).joins(joins_cond).where(where_cond).inject([]) do |result, field|
      col_name = field.flexifield_def_entry&.flexifield_name || field.prefered_ff_col
      col_name = field.vir_to_ffs_col(col_name) if field.non_filterable_field?
      result << col_name
      field_hash[:deleted] = true if field.deleted?
      used_nested_fields(field, field_hash, result) if field.field_type.to_sym.eql?(:nested_field)
      result.flatten.compact.uniq
    end || []
  end

  def translated_label_in_portal
    return I18n.t("ticket_fields.fields.#{label_in_portal.downcase}", default: label_in_portal) if default?
    CustomTranslate.label(label_in_portal)
  end

  def user_label
    User.current.agent? ? translated_label : translated_label_in_portal
  end

  def translated_label
    return I18n.t("ticket_fields.fields.#{label.downcase}", default: label) if default?
    CustomTranslate.label(label)
  end

  def translated_label_in_portal
    return I18n.t("ticket_fields.fields.#{label_in_portal.downcase}", default: label_in_portal) if default?
    CustomTranslate.label(label_in_portal)
  end

  # For analytics handling.
  # paragraph field - cpf_01 to ff_text01 and text field - ffs_01 to ctf_01
  def field_column_name
    col_name = column_name.presence
    col_name = prefered_ff_col if global_field? && !is_default_field?
    col_name
  end

  # Using flexifield_def_entry&.flexifield_name || prefered_ff_col will have post deletion issues.
  def column_name
    flexifield_def_entry&.flexifield_name
  end

  def non_filterable_field?
    false
  end

  def trigger_sb_post_create
    trigger_sb_central_changes
    clear_nested_ticket_fields_cache
  end

  def trigger_sb_post_update
    trigger_sb_central_changes
    clear_nested_ticket_fields_cache
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def prefered_col_name
    flexifield_def_entry&.flexifield_name || prefered_ff_col
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def archived_field?
    state == Helpdesk::TicketField::FIELD_STATES[:archived]
  end

  def global_field?
    workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def export_name
    is_default_field? ? name : trim_name(name)
  end

  def im_visibility
    false
  end

  def im_parent
    ticket_field
  end
  alias_method :im_dependency_root, :im_parent

  def picklist_values_by_display_id
    ticket_field.nested_choice_hash_by_level(level).collect { |ch| [ ch[:value], ch[:display_id], ch[:parent_choice_display_id] ] }
  end

  def sync_field_to_central
    push_to_central_v2(collect_properties_v2( { payload_type: 'nested_ticket_field_sync' } ))
  end

  private

  def used_nested_fields(field, field_hash, result)
    nested_tkt_fields = field.nested_ticket_fields
    nested_tkt_fields.each do |nf|
      result << nf.flexifield_def_entry.flexifield_name
    end
    field_hash[:deleted] = true if nested_tkt_fields.map(&:deleted).include?(true)
  end

  def where_cond_join_type_for_field_limits
    [['ff.flexifield_coltype IN (?)', 'dropdown'], 'INNER']
  end

  def trim_name(_name)
    begin
      _name[0..(_name.rindex('_') - 1)]
    rescue
      _name
    end
  end

  def config_module_type
    'TicketFieldConfiguration'
  end

  def format_api_name
    [ticket_field&.api_name, self.class.api_name_formator(trim_api_name(label, length: 58))].compact.join(API_NAME_MODULE_SEPARATOR)
  end
end
