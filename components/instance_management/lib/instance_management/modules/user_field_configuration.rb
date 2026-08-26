# frozen_string_literal: true

module InstanceManagement
  module Modules
    class UserFieldConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.all_contact_fields.includes(%i[user_field_group custom_field_choices]).order(position: :asc)
      end

      # Need to remove post analysing cache miss as contact choice list can be huge
      # 1003 is dropdown code used in vendor form, need
      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        resolved_value = nil
        Account.current.all_contact_fields.where(field_type: 1003).includes(:custom_field_choices).each do |contact_field|
            next if contact_field.custom_field_choices.blank?
            resolved_value =  contact_field.custom_field_choices.find { |choice| choice.api_name.eql?(api_name) }&.value
            break if resolved_value.present?
        end
        resolved_value
      end

      def export(model)
        ContactFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(field, api_name, model_hash, import_options = {})
        field ||= scoper.new(api_name: api_name)
        user_field_group_api_name = model_hash.delete(:user_field_group_api_name)
        model_hash[:user_field_group_id] = resolve(:UserFieldGroupConfiguration , user_field_group_api_name) unless Account.current.old_sandbox?
        tranform_choices(field, model_hash)
        field = account_clone? ? ContactField.acts_as_list_no_update { import_field(field, model_hash) } : import_field(field, model_hash)
        import_result(:completed, field)
      end

      private

      def import_field(field, model_hash)
        return field.update_field(model_hash.except!(:name)) unless field.new_record?
        ContactField::DEFAULT_FIELD_PROPS.key?(model_hash[:field_type].to_sym) ? create_default_field(model_hash, field) : ContactField.create_field(model_hash)
      end

      def tranform_choices(field, model_hash)
        return if model_hash[:choices].blank?

        choice_hash = model_hash.delete(:choices)
        api_name_mapper = field.new_record? ? {} : field.custom_field_choices.map { |c| [c.api_name, c.id] }.to_h
        new_api_names = choice_hash.map { |c| c[:api_name] }.to_set

        position = 1
        choice_hash.each do |choice|
          choice[:id] = api_name_mapper[choice[:api_name]]
          choice[:position] = position
          position += 1
        end
        model_hash[:custom_field_choices_attributes] = choice_hash
      end

      def create_default_field(model_hash, field)
        model_hash[:contact_form_id] = contact_form.id
        model_hash[:column_name] = 'default'
        field.assign_attributes(model_hash)
        field.save!
        field
      end

      def contact_form
        @contact_form ||= Account.current.contact_form
      end

      def populate_all_configuration
        super
        scoper.find_each(batch_size: 300) do |record|
          next if record.custom_field_choices.blank?
          record.class.safe_send(:bulk_populate_configuration, record.custom_field_choices)
        end
      end

      def verify_all_configurations
        scoper.find_each(batch_size: 300) do |record|
          validate_configuration(record)
          verify_in_batches(record.custom_field_choices)
        end
        instance_config_ids_tracker
      end

      def construct_hyperlink(model)
        "/admin/user_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
