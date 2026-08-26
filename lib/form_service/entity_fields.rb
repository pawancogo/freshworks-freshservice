# frozen_string_literal: true

module FormService
  module EntityFields
    extend self

    FIELD_TYPE_TO_FORMSERV_TYPE_MAP = Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.each_with_object({}) { |i, result| result[i[0]] = i[2] }.deep_freeze

    def get_default_fields
      status_choices = [
        { id: 'draft', value: 'Draft', position: 1 },
        { id: 'active', value: 'Active', position: 2 }
      ]
      email_domains_field_options = {
        multiple: true, creatable: true, allowCreateOnBlur: true, allowClear: true
      }
      workspace_ids_field_options = {
        multiple: true, creatable: false, allowCreateOnBlur: true, allowClear: true
      }

      [
        build_field('itil.entity.form_fields.label.name', 'name', 'name',
                    'itil.entity.form_fields.placeholder.name', :custom_text, true, true, 1),
        build_field('itil.entity.form_fields.label.status', 'status', 'status',
                    '', :custom_dropdown, true, true, 2, choices: status_choices),
        build_field('itil.entity.form_fields.label.description', 'description', 'description',
                    'itil.entity.form_fields.placeholder.description', :custom_paragraph, true, false, 3),
        build_field('itil.entity.form_fields.label.email_domains', 'email_domains', 'empty',
                    'itil.entity.form_fields.placeholder.email_domains', :custom_auto_complete, true, false, 4,
                    field_options: email_domains_field_options),
        build_field('itil.entity.form_fields.label.workspace_ids', 'workspace_ids', 'empty',
                    'itil.entity.form_fields.placeholder.workspace_ids', :custom_auto_complete, true, false, 5,
                    field_options: workspace_ids_field_options),
        build_field('itil.entity.form_fields.label.language', 'language', 'empty',
                    'itil.entity.form_fields.placeholder.language', :custom_dropdown, true, false, 6,
                    choices: language_choices),
        build_field('itil.entity.form_fields.label.timezone', 'timezone', 'empty',
                    'itil.entity.form_fields.placeholder.timezone', :custom_dropdown, true, false, 7,
                    choices: timezone_choices)
      ]
    end

    private

    def indexed_choices(collection)
      choices = []
      index = 0
      collection_size = collection.size
      while index < collection_size
        choices << yield(index, collection[index])
        index += 1
      end
      choices
    end

    def language_choices
      indexed_choices(I18n.available_locales_with_name) do |index, (locale_name, locale_id)|
        { id: locale_id.to_s, value: locale_name, position: index + 1 }
      end
    end

    def timezone_choices
      indexed_choices(ActiveSupport::TimeZone.all) do |index, time_zone|
        { id: time_zone.name, value: time_zone.to_s, position: index + 1 }
      end
    end

    def build_field(label, name, column_name, placeholder, field_type, default, required, position, options = {})
      {
        label: label.freeze,
        name: name.freeze,
        column_name: column_name,
        placeholder: placeholder.freeze,
        type: FIELD_TYPE_TO_FORMSERV_TYPE_MAP[field_type],
        default: default,
        required: required,
        custom: false,
        editable: false,
        position: position,
        deleted: false,
        visible: true,
        choices: options[:choices] || [],
        field_options: options[:field_options],
        fields: []
      }.compact
    end
  end
end
