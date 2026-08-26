# frozen_string_literal: true
module Itil
  module FormFields
    class FieldPayloadBuilder
      def initialize(field_details:, field_override:, action: :create)
        @field_details = field_details
        @field_override = field_override
        @action = action
      end

      def build
        ::FormService::Field::PayloadBuilder.new(template: field_template).build
      end

      private

      def field_template
        ::FormService::Field::TemplateBuilder.new(overriden_field: @field_override, field_config: field_config).build
      end

      def field_config
        {}.tap do |field_hash|
          field_hash[:id] = field_id
          field_hash[:name] = field_name if @action == :create
          field_hash[:type_key] = ::FormService::Field::Constants::LEGACY_TO_FORMSERV_FIELD_TYPE.fetch(@field_details[:field_type], @field_details[:field_type])
          field_hash[:default] = !!!(@field_details[:field_type] =~ Regexp.new('^(custom|nested)'))
          field_hash[:required] = @field_details[:required]
          field_hash[:position] = @field_details[:position]
          field_hash[:field_type] = @field_details[:field_type]
          field_hash[:choices] = build_choices
          field_hash[:dependent] = dependent_field?
          keys = %i[label description visible_in_portal editable_in_portal required_in_portal required_for_closure deleted]
          keys.each { |key| conditional_info(key, field_hash) }
        end
      end

      def conditional_info(key, field_hash)
        field_hash[key] = @field_details[key] if @field_details.key?(key)
      end

      def field_name
        name_generator = ::Field::FieldNameGenerator.new([], { suffix: "_#{Account.current.id}", prefix: nil, unique_name: false })
        name_generator.generate(@field_details[:label])
      end

      def build_choices
        return [] if skip_choices?

        set_parent_info unless dependent_field?

        choices_override = @field_override.choices unless @action == :create

        if current_field_type?(:status)
          ::FormService::FieldChoices::StatusChoicesTemplateBuilder.new(choice_config_list: @field_details[:choices], choices_override: choices_override).build
        else
          ::FormService::FieldChoices::TemplateBuilder.new(choice_config_list: @field_details[:choices], choices_override: choices_override).build
        end
      end

      def set_parent_info
        @field_details[:choices].each do |choice|
          choice[:parent_id] = field_id
          choice[:parent_type] = :field
        end
      end

      def field_id
        @field_id ||= begin
          @field_details[:virtual_id] || @field_details[:id]
        end
      end

      def skip_choices?
        @field_details[:choices].blank? || (default_field? && !(current_field_type?(:category) || current_field_type?(:status)))
      end

      def dependent_field?
        !!(@field_details[:field_type] =~ Regexp.new('^nested'))
      end

      def default_field?
        !!(@field_details[:field_type] =~ Regexp.new('^default'))
      end

      def current_field_type?(field_type)
        @field_details[:field_type] == ::FormService::Field::Constants::FIELD_TYPE_BY_NAME[field_type.to_sym]
      end
    end
  end
end
