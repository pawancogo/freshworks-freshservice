# frozen_string_literal: true
module FormFieldConcerns
  module FieldConfiguration
    extend ActiveSupport::Concern

    included do
      include ::InstanceManagement::ConfigurationConcern
      include ::InstanceManagementConcerns::ApiNameGenerator
      before_save :set_api_name
      before_save :set_choices_api_name
      alias_attribute :configuration_label, :label
      alias_attribute :api_name, :im_api_name

      def im_api_name
        # Adding name for backward compatibility since field_options['im_api_name'] will blank without migration
        field_options['im_api_name'] || field_api_name
      end

      def set_api_name
        return if field_options['im_api_name'].present? || _parent_form.api_name.blank?
        field_options.merge!({ im_api_name: field_api_name })
      end

      def field_api_name
        f_api_name = self.class.api_name_formator(format_api_name)
        f_count = _parent_form.flat_fields.select { |field| field.field_options['im_api_name'].present? && field.field_options['im_api_name'].start_with?("#{f_api_name}") }.count
        return f_api_name if f_count.zero?
        "#{f_api_name}__#{f_count.to_s(16)}"
      end

      def set_choices_api_name
        return unless field_type.eql?(:custom_dropdown)

        @choice_api_names = (choices || []).collect(&:api_name)
        choices.each do |choice|
          api_name = [im_api_name, trim_api_name(self.class.api_name_formator(choice.value), length: 58)].compact.join(::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR)
          choice.api_name ||= generate_choice_api_name(api_name, 0)
        end
        @choice_api_names = nil
      end

      def generate_choice_api_name(api_name, count)
        curr_api_name = (count > 0) ? "#{api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_INCREMENT_SEPARATOR}#{count}" : api_name
        unless curr_api_name.in?(@choice_api_names)
          @choice_api_names << curr_api_name
          return curr_api_name
        end
        count += 1
        generate_choice_api_name(api_name, count)
      end

      def format_api_name
        f_name = name.ends_with?("_#{Account.current.id}") ? name.sub(/_[^_]+\z/, '') : name
        trim_api_name(f_name, length: 50)
      end

      def im_required
        choices.count.positive?
      end

      def im_parent
        _parent_form
      end

      def workspace_field?
        default? && name.eql?('workspace_id')
      end

      def populate_configuration?
        return true unless respond_to?(:workspace_field?) && workspace_field?
        Account.current.workspaces_from_cache.length > Workspace::SINGLE_WORKSPACE_LENGTH
      end
    end
  end
end
