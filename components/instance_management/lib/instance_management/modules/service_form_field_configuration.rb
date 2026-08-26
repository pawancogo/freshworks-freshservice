# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ServiceFormFieldConfiguration < InstanceManagement::Core::Configuration
      def scoper
        service_form.fields
      end

      def find_configs_by_api_names(api_names)
        scoper.select { |field| api_names.include?(field.api_name) }.index_by(&:api_name)
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        scoper.find { |field| api_name.eql?(field.api_name) }
      end

      def export(model)
        ServiceFormFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(object, api_name, model_hash, import_options = {})
        field = find_config_by_api_name(api_name)
        if field
          raise InstanceManagement::Exceptions::ImportValidationException.new('Validation failed: Field Type is different in target account') if field.type != model_hash[:type]
          api_name_mapper = field.choices.map { |choice| [choice.internal_name, choice.id] }.to_h
          model_hash[:custom_field_choices_attributes] = import_choices(model_hash, api_name_mapper) if model_hash[:choices].present?
          field = service_form.update_field(field.id, model_hash.except(:name), true)
        else
          model_hash[:custom_field_choices_attributes] = import_choices(model_hash, {}) if model_hash[:choices].present?
          field = service_form.create_field(model_hash, true)
        end
        validate_and_raise_if_error(field)
        post_import(service_form, field)
        import_result(:completed, field)
      end

      private

      ## Needs Override
      def service_form
      end

      def post_import(service_form, service_field)
      end

      def import_choices(model_hash, api_name_mapper)
        choice_stored_as_id ? import_choices_for_id(model_hash, api_name_mapper) : import_choices_for_value(model_hash, api_name_mapper)
      end

      def import_choices_for_value(model_hash, api_name_mapper)
        choice_hash = model_hash.delete(:choices) || {}
        position = 1
        choice_hash.each do |choice|
          choice_api_name = choice[:internal_name]
          choice[:id] = api_name_mapper[choice_api_name]
          choice[:position] = position
          position += 1
        end
        choice_hash
      end

      def import_choices_for_id(model_hash, api_name_mapper)
        choice_hash = model_hash.delete(:choices) || {}

        position = 1
        default_choice_id_map = default_choices_map(model_hash)
        max_id = api_name_mapper.blank? ? default_choice_id_map.values.max.to_i : api_name_mapper.values.max.to_i

        choice_hash.each do |choice|
          choice_api_name = choice[:internal_name]
          choice[:id] = api_name_mapper[choice_api_name] || default_choice_id_map[choice[:value]] || max_id = max_id + 1
          choice[:position] = position
          position += 1
        end
        choice_hash
      end

      def default_choices_map(model_hash)
        return {} unless model_hash[:default]
        default_choices = FormService::ItTaskFields.get_default_field_choices(model_hash[:name]) || []
        default_choices.map { |choice| [choice[:value], choice[:id]] }.to_h
      end

      def choice_stored_as_id
        true
      end

      def populate_all_configuration
        service_form.safe_send(:populate_field_configurations)
      end

      def validate_and_raise_if_error(field)
        return unless field.errors.messages.any?
        error_messages = field.errors.messages.map do |key, val|
          formatted_val = val.is_a?(Array) ? val.join(',') : val
          "#{key}: #{formatted_val}"
        end
        raise InstanceManagement::Exceptions::ImportValidationException.new("Validation failed: #{error_messages}")
      end
    end
  end
end
