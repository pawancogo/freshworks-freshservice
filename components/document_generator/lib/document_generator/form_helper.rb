# frozen_string_literal: true

module DocumentGenerator
  module FormHelper
    extend InstanceManagementConcerns::ApiNameGenerator::ClassMethods

    FIELD_NAME_PREFIX = 'cf_'

    module_function

    # Generate unique name by appending incrementing counter if base_name already exists
    # Example: "status" with existing ["status", "status_1"] => "status_2"
    def generate_unique_name(base_name, existing_names, separator: '_')
      return base_name unless existing_names.include?(base_name)

      counter = 1
      loop do
        candidate = "#{base_name}#{separator}#{counter}"
        return candidate unless existing_names.include?(candidate)

        counter += 1
      end
    end

    # Example: "{{Customer Name}}" => "Customer Name"
    def placeholder_to_label_name(placeholder)
      match = placeholder.to_s.match(/\{\{\s*(.+?)\s*\}\}/)
      match ? match[1].strip : nil
    end

    # Convert label to ASCII-only base name
    # Non-ASCII labels fall back to 'field'
    def label_to_ascii_name(label)
      return 'unnamed' if label.blank?

      formatted = api_name_formator(label)
      formatted.ascii_only? ? formatted : 'field'
    end

    # Generate unique ASCII-only field name from label
    # Example: "Customer Name" => "cf_customer_name"
    # Example: "顧客名" => "cf_field" (or "cf_field_1" if exists)
    def generate_field_name(label, existing_names)
      base_name = "#{FIELD_NAME_PREFIX}#{label_to_ascii_name(label)}"
      generate_unique_name(base_name, existing_names)
    end

    # Generate unique api_name (can contain non-ASCII)
    # Example: "Customer Name" => "customer_name"
    # Example: "顧客名" => "顧客名"
    def generate_api_name(label, existing_api_names)
      return nil if label.blank?

      base_api_name = api_name_formator(label)
      generate_unique_name(base_api_name, existing_api_names)
    end

    # Generate internal_name for a choice based on api_name and choice value
    # Example: api_name="status", value="Active" => "status::active"
    def generate_choice_internal_name(api_name, choice_value)
      return nil if api_name.blank? || choice_value.blank?

      formatted_value = api_name_formator(choice_value.to_s)
      "#{api_name}::#{formatted_value}"
    end

    # Generate unique internal_name for a choice
    def generate_unique_choice_internal_name(api_name, choice_value, existing_internal_names)
      base_internal_name = generate_choice_internal_name(api_name, choice_value)
      generate_unique_name(base_internal_name, existing_internal_names)
    end

    # Ensure unique field names and api_names for new fields
    def unique_field_names(form, new_fields)
      existing_names = form.fields.map(&:name)
      existing_api_names = form.fields.filter_map { |f| f.field_options[:api_name] }

      new_fields.each do |field|
        field[:field_options] ||= {}

        # Generate unique ASCII field name
        field[:name] = generate_field_name(field[:label], existing_names)
        existing_names << field[:name]

        # Generate unique api_name
        base_api_name = field[:field_options][:api_name]
        field[:field_options][:api_name] = generate_api_name(field[:label], existing_api_names) if base_api_name.blank?
        existing_api_names << field[:field_options][:api_name]
      end
    end

    def build_lookup_options(field_options)
      return {} if field_options.blank?

      { data_source: field_options[:data_source].to_s, link: DocumentTemplateForm::LOOKUP_CHOICES_LINK }.tap do |opts|
        opts[:display_attribute] = field_options[:display_attribute] if field_options[:display_attribute].present?
      end
    end

    def choice_field_type?(type)
      DocumentTemplateForm::CHOICE_FIELD_TYPES.include?(type.to_s)
    end

    def lookup_field_type?(type)
      type.to_s == 'lookup'
    end

    # method to keep placeholders and form field in sync until list view feature is opened up
    def sync_default_form(template)
      form = template.form || template.build_form
      form.name = template.name + ' Form'
      labels = template.placeholders.filter_map { |p| placeholder_to_label_name(p) }

      # Build mandatory status lookup from first linked catalog item
      mandatory_lookup = build_mandatory_lookup(template)

      # Keep only existing fields that match current placeholders
      new_fields = fetch_new_fields(form, labels, mandatory_lookup)
      delete_fields = fetch_delete_fields(form, labels)

      if delete_fields.length == form.fields.length && form.id != nil
        form.bulk_update_fields(fields: [])
      else
        delete_fields.each do |field|
          form.delete_field(field.id, false)  # save_flag=false: local delete only
        end
      end

      # Update required status for existing fields
      update_existing_fields_required(form, mandatory_lookup)

      unique_field_names(form, new_fields)

      form.fields = new_fields
      form.save!
    end

    # Build a lookup hash mapping placeholder labels to their mandatory status
    # Returns empty hash if no catalog items linked (field_required? will default to true)
    def build_mandatory_lookup(template)
      first_item = template.catalog_items.first
      return {} if first_item.blank?

      mappings = first_item.placeholder_mappings
      template.placeholders.each_with_object({}) do |placeholder, lookup|
        label = placeholder_to_label_name(placeholder)
        next if label.blank?

        mapping = mappings[placeholder]
        # mandatory if mapping is blank OR mapping[1] is truthy
        lookup[label] = mapping.blank? || mapping[1]
      end
    end

    # Determine if a field should be required based on mandatory_lookup
    # Defaults to true if label not found in lookup (covers no catalog items case)
    def field_required?(label, mandatory_lookup)
      mandatory_lookup.fetch(label, true)
    end

    def update_existing_fields_required(form, mandatory_lookup)
      form.fields.each do |field|
        field.required = field_required?(field.label, mandatory_lookup)
      end
    end

    def fetch_delete_fields(form, labels)
      form.fields.reject { |f| labels.include?(f.label) }
    end

    def fetch_new_fields(form, labels, mandatory_lookup)
      existing_labels = form.fields.map(&:label)
      new_labels = labels - existing_labels

      new_labels.map do |label|
        {
          label:,
          type: 1, # text
          required: field_required?(label, mandatory_lookup),
          column_type_blob: true,
          default: false
        }
      end
    end
  end
end
