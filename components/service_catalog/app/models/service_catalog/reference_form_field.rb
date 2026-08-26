# frozen_string_literal: true
module ServiceCatalog
  class ReferenceFormField < ::Catalog::ItemFormField
    include ::Formserv::FormField
    include ::InstanceManagement::ConfigurationConcern
    include ::InstanceManagementConcerns::ApiNameGenerator
    include ::Formserv::CentralService
    inherits_field field_choice_class: 'ServiceCatalog::ReferenceFormFieldChoice',
                   form_id: 'service_form_id'

    # Maximum nesting levels for dependent dropdown fields
    # Level 0: Parent, Level 1: Child, Level 2: Grandchild (final level)
    MAX_PICKLIST_NESTING_DEPTH = 2

    delegate :workspace_id, to: :_parent_form

    alias_attribute :api_name, :im_api_name
    alias_attribute :configuration_label, :label_value

    before_save :set_im_api_name
    before_save :set_field_choices_api_name
    before_save :trim_label, if: Proc.new { (label.length > 255 && !content_field?) || (content_field? && field_options['content_name'].length > 255) }
    before_save :validate_field_choice_length, if: Proc.new { !deleted && (dropdown? || nested_field?) }
    before_save :trim_content_details, if: -> { content_field? }
    validate :lookup_field_params, if: Proc.new { !deleted && lookup_field? }
    before_save :bo_lookup_params, if: Proc.new { !deleted && (lookup_field? || multi_lookup_field?) && bo_lookup? }
    before_save :transform_validation_constraint, if: -> { field_options.present? && field_options[:validation_constraint].present? }
    before_save :set_reference_attributes

    MODULE_API_NAME = 'service_catalog_reference_form'

    # To skip update_meta_from_service on formserv gem
    def choices=(field_choices)
      @choices = [] if multi_select_dropdown? # to avoid sending _destroy key for deleted choices
      super(field_choices)
    end

    # We remove reference_attributes as it is not required in linked derived field. Removing api_name as derived field will have it's own api_name assigned during creation.
    def link_field_options
      field_options_hash = field_options
      field_options_hash[:conditions] = field_options_hash[:conditions].to_json if field_options_hash[:conditions].present? && !field_options_hash[:conditions].is_a?(String)
      field_options_hash.delete(:reference_attributes)
      field_options_hash.delete(:im_api_name)
      field_options_hash
    end

    def field_type
      case service_field_type
      when :custom_dropdown
        dependent? ? 'nested_field' : 'custom_dropdown'
      else
        service_field_type.to_s
      end
    end

    # Overridding to support nil column names
    def field_column_name
    end

    def translated_field_type
      I18n.t("sr_shared_fields.translated_types.#{field_type}")
    end

    # Overriding to limit new field check for shared fields to just id.
    def new_field?
      id.blank?
    end

    # Overriding to support nil column names
    def compute_ms_column
      nil
    end

    # Overriding to support nil column names
    def compute_attachment_column
      nil
    end

    def dependent?
      dependent = Formserv::Constants::DEPENDENT_SELECT_TYPES.include?(fserv_dom_type)
      dependent && ((root_field.present? ? root_field.field_options[:dependent] : field_options[:dependent]).to_s == 'true')
    end

    def validate_uniqueness_for_api_name
      current_label = label_value.downcase
      current_name = field_api_name(nested_field?)
      @parent_form.flat_fields.each do |field|
        if current_label == field.label_value.downcase
          error_message = :duplicate_field_label
        elsif current_name == field.field_api_name(field.nested_field?)
          error_message = :duplicate_field_name
        end
        if error_message.present?
          base_field = parent_field.present? ? root_field : self
          base_field.errors.add(:errors, error_message)
          return
        end
      end
    end

    # Overriding this as gem has column_name check which is not applicable for reference form fields.
    def populate_meta_data
      strip_label
      return if id.present?
      super
    end

    def blueprint
      ::ReferenceForm::FieldBlueprint
    end

    def central_v2_target
      :shared_field
    end

    # This is the same method as api_name present in Catalog::ItemFormField. As api_name is being used for IM in this model, we defined field_api_name for uniqueness check.
    def field_api_name(nested = false)
      range_end = (!Current.private_api? || name.ends_with?("_#{Account.current.id}")) ? -2 : -1 # For Public APIs we are always removing the suffix for now
      if name.start_with?('cf_')
        @field_api_name ||= format_api_name(name, 1, range_end)
      else
        @field_api_name ||= format_api_name(name, 0, range_end)
      end
    end

    def archived?
      (field_options.key?(:archived) && field_options[:archived] == 'true')
    end

    def update_in_progress?
      (field_options.key?(:update_in_progress) && field_options[:update_in_progress] == 'true')
    end

    def nested_field?
      dependent? && parent_field
    end

    def date_time_field?
      field_type == 'custom_date_time'
    end

    # Cache method for picklist values
    def service_catalog_shared_fields_picklist_value_from_cache
      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      workspace.service_catalog_shared_field_picklist_value_from_cache(id)
    end

    # Builds nested picklist structure for dependent dropdowns
    # Supports 3 total levels: Parent (depth 0) -> Child (depth 1) -> Grandchild (depth 2)
    # This is used by Custom Objects to get the full choice hierarchy
    #
    # @return [Array<Hash>] Array of choice hashes with nested_options
    #
    # @example Simple dropdown field
    #   field.build_nested_picklist
    #   # => [
    #   #   { id: "uuid-1", display_id: "uuid-1", value: "Option 1" },
    #   #   { id: "uuid-2", display_id: "uuid-2", value: "Option 2" }
    #   # ]
    #
    # @example Dependent dropdown (2 levels)
    #   field.build_nested_picklist
    #   # => [
    #   #   {
    #   #     id: "uuid-1",
    #   #     display_id: "uuid-1",
    #   #     value: "Parent Option",
    #   #     nested_options: [
    #   #       { id: "child-1", display_id: "child-1", value: "Child Option" }
    #   #     ]
    #   #   }
    #   # ]
    def build_nested_picklist
      return [] if choices.blank?

      choices.collect do |choice|
        build_choice_with_nested_options(choice, depth: 0)
      end
    end

    # Recursively builds choice hash with nested options
    # Supports 3 levels total: depth 0 (parent), depth 1 (child), depth 2 (grandchild)
    # Stops adding nested_options when depth reaches MAX_PICKLIST_NESTING_DEPTH (grandchild is final)
    def build_choice_with_nested_options(choice, depth:)
      choice_hash = {
        id: choice.id,
        display_id: choice.id,
        value: choice.value
      }

      # Only add nested_options if we haven't reached the final level
      # depth 0 (parent) can add child, depth 1 (child) can add grandchild, depth 2 (grandchild) stops
      if depth < MAX_PICKLIST_NESTING_DEPTH && nested_fields_present? && dependent_choices_present?(choice)
        nested_field = fields.first
        nested_choice_ids = choice.dependent_ids[:choice]

        choice_hash[:nested_options] = build_nested_choices_for_ids(
          nested_field,
          nested_choice_ids,
          depth: depth + 1
        )
      end

      choice_hash
    end

    # Builds nested choices for given choice IDs
    def build_nested_choices_for_ids(field, choice_ids, depth:)
      return [] if field.blank? || choice_ids.blank?
      return [] unless field.respond_to?(:choices) && field.choices.present?

      field.choices
        .select { |c| choice_ids.include?(c.id) }
        .collect { |c| field.build_choice_with_nested_options(c, depth: depth) }
    end

    # Checks if this field has nested dependent fields (for picklist building)
    def nested_fields_present?
      field_type == 'nested_field' && fields.present?
    end

    # Checks if choice has dependent choices defined
    def dependent_choices_present?(choice)
      choice.respond_to?(:dependent_ids) &&
        choice.dependent_ids.is_a?(Hash) &&
        choice.dependent_ids[:choice].present?
    end

    def validation_enabled?
      field_options.dig('validation_constraint').present?
    end

    private

    def set_im_api_name
      return if id.present? || field_options['im_api_name'].present?
      field_options[:im_api_name] = field_im_api_name
    end

    # example api_name: `it::service_catalog_reference_form::department`, `hr::service_catalog_reference_form::location`
    def field_im_api_name
      f_api_name = [get_workspace_api_name, MODULE_API_NAME, self.class.api_name_formator(display_name)].compact.join(::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR)
      f_count = _parent_form.flat_fields.count { |field| field.field_options['im_api_name'].present? && field.field_options['im_api_name'].start_with?("#{f_api_name}") }
      return f_api_name if f_count.zero?
      "#{f_api_name}__#{f_count.to_s(16)}"
    end

    def set_field_choices_api_name
      return unless root_field.blank? && (field_type.in?(%w(custom_dropdown custom_multi_select_dropdown nested_field)))
      set_choices_api_name(self)
    end

    def config_module_type
      :ServiceCatalogSharedFieldConfiguration
    end

    def im_visibility
      nested_field? ? false : true
    end

    def set_reference_attributes
      @field_options[:reference_attributes] = { label: @label, placeholder: @placeholder, required: @required, deleted: @deleted }.to_json
    end

    def get_workspace_api_name
      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      workspace.api_name
    end

    def strip_label
      if content_field?
        field_options[:content_name]&.strip!
      else
        self.label = label.strip
      end
    end
  end
end
