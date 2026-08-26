class Itil::NestedField < ApplicationRecord
   include Itil::SaveModelChanges
   include ::UtilityConcerns::CentralService
   include ::InstanceManagementConcerns::SandboxConcern
   include ::InstanceManagementConcerns::ApiNameGenerator
   include ::InstanceManagement::ConfigurationConcern
   include Itil::FieldLabelHelper
   include IdGeneratorConcern

   self.table_name = "itil_nested_fields"

  id_generator_options(
    table: 'formserv_field_id_generator',
    enabled: -> (_record) { Account.current.itil_field_id_generator_enabled? }
  )

   belongs_to_account
   belongs_to :custom_form_field, class_name: "Itil::CustomFormField"
   belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

   central_publishable central_target: :itil_nested_field, blueprint: Itil::NestedFieldBlueprint

   before_validation :set_module_type, on: :create, unless: -> { Account.current&.new_signup? }
   before_validation :strip_label
   validate :populate_label, :set_nested_column_name, on: :create

   validates_presence_of :name
   handle_record_not_unique(index: 'index_itil_nested_fields_on_acc_module_type_ws_name', message: { name: :taken })

   scope :visible, -> { where(deleted: false) }
   xss_sanitize only: [:name,:label,:description], plain_sanitizer: [:name, :label, :description]

   handle_sandbox_operation parent_module: 'itil/custom_form_field', parent_column: :custom_form_field_id

   alias_attribute :title, :label
   populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

   include Itil::FactoryReports::SchemaChangePublisher

   CATEGORY_LEVELS = [:sub_category, :item_category]

   def dom_type
      "dropdown_blank"
   end

   def field_name
      name
   end

   def is_default_field?
     CATEGORY_LEVELS.include?(self.name.to_sym)
   end
   alias_method :default_field?, :is_default_field?

   def field_type
     "nested_child"
   end

   def dropdown_selected(dropdown_values, selected_value)
       selected_value = dropdown_values.select { |i| i[1] == selected_value }.first
       (selected_value && !selected_value[0].blank?) ?  selected_value[0] : ""
   end

   def populate_label
      self.label = name.titleize if label.blank?
   end

   def translated_label(unescape_html = false, skip_custom_field_translation = false)
      return I18n.t("#{module_type.demodulize.tableize}.fields.#{name}") if is_default_field?
      return unescape_html ? CGI.unescapeHTML(label) : label if skip_custom_field_translation
      unescape_html ? CustomTranslate.unescaped_label(label) : CustomTranslate.label(label)
   end

   def set_nested_column_name
    return if is_default_field?
    hash = {}
    if workspace.try(:global_workspace?)
      col_name = ("#{custom_form_field.type}::GLOBAL_FIELD_COLUMNS".constantize[:custom_dropdown] - used_columns(hash)).first
    else
      col_name = ("#{custom_form_field.type}::FIELD_COLUMN_MAPPING".constantize["dropdown"][1] - used_columns(hash)).first
    end
    self.errors.add(:base, hash[:deleted] ? I18n.t('itil.field_templates.shortly_available') : I18n.t('itil.field_templates.limit_reached')) and return false if col_name.blank?
    self.column_name = col_name
   end

    def workspace
      Workspace.current_workspace(workspace_id)
    end

    def global_field?
      workspace.try(:global_workspace?)
    end

   USED_COLUMNS_TYPE = ["nested_field", "custom_text", "custom_dropdown"].deep_freeze
   private_constant :USED_COLUMNS_TYPE

   def used_columns(nested_field)
    used_column_scope.inject([]) do |array, field|
       array << field.column_name
       if field.field_type.to_sym == :nested_field
          array << field.nested_fields.map(&:column_name)
          nested_field[:deleted] = true if field.nested_fields.map(&:deleted).include?(true)
       end
       nested_field[:deleted] = true if field.deleted?
       array.flatten.compact
     end  || []
   end

   def used_column_scope
    if account.is_sandbox? && account.multi_workspace_mode?
      account.safe_send("#{demodularize_item}").includes(:nested_fields).where(field_type: USED_COLUMNS_TYPE, workspace_id: workspace_id)
    else
      Workspace.current.safe_send("#{demodularize_item}").includes(:nested_fields).where(field_type: USED_COLUMNS_TYPE)
    end
   end

   def demodularize_item
    custom_form_field.type.demodulize.underscore.pluralize
   end

   def audit_changed?
    @model_changes.present?
   end
   
   def field_display_name
    is_default_field? ? name : name.split('_')[0..-2].join('_')
   end 

   def parse_model_changes(_changes)
     if _changes.has_key?(:custom_form_field_id)
       _changes[:field_id] = _changes.delete(:custom_form_field_id)
     end
     _changes
   end

   def multi_select_field?
    false
   end

   def all_lookup_field?
    false
   end

   def export_name
    is_default_field? ? name : custom_form_field.safe_send(:trim_name, name)
   end

   def im_visibility
    false
   end

   def im_parent
    custom_form_field
   end
   alias_method :im_dependency_root, :im_parent

    def picklist_values_by_display_id
      custom_form_field.nested_choice_hash_by_level(level).collect { |ch| [ch[:value], ch[:display_id], ch[:parent_choice_display_id]] }
    end

    def sync_itil_nested_field_to_central
      push_to_central_v2(collect_properties_v2( { payload_type: 'itil_nested_field_sync' } ))
    end

  private

   def config_module_type
    "#{custom_form_field.type.demodulize}Configuration"
   end

   def set_module_type
      self.module_type = self.custom_form_field.type
   end

   def push_to_central_v2?
     model_changes.any? #Only non empty model changes
   end

   def format_api_name
    [custom_form_field&.api_name, self.class.api_name_formator(trim_api_name(label, length: 58))].compact.join(API_NAME_MODULE_SEPARATOR)
   end

   def api_name_scoper
    Itil::NestedField.where(account_id: Account.current.id, module_type: module_type, workspace_id: workspace_id)
   end
end
