# frozen_string_literal: true
module Itil
  module FormFields
    class DependentFieldPayloadBuilder
      def initialize(field_details:, field_override_by_level:, action: :create)
        @field_details = field_details.with_indifferent_access
        @field_override_by_level = field_override_by_level
        @action = action
      end

      def build
        @choices_by_level = group_choices_by_level
        field_hash = Itil::FormFields::FieldPayloadBuilder.new(
          field_details: level_field_hash(1), field_override: @field_override_by_level[:level1], action: @action
        ).build
        field_hash[:fields] = [build_second_level_field]
        field_hash
      end

      private

      def build_second_level_field
        field_hash = Itil::FormFields::FieldPayloadBuilder.new(field_details: level_field_hash(2), field_override: @field_override_by_level[:level2], action: @action).build
        field_hash[:fields] = [build_third_level_field] if @choices_by_level[:level3].present?
        field_hash
      end

      def build_third_level_field
        Itil::FormFields::FieldPayloadBuilder.new(field_details: level_field_hash(3), field_override: @field_override_by_level[:level3], action: @action).build
      end

      def level_field_hash(level)
        if level == 1
          field_hash = @field_details.dup
          field_hash[:field_type] = 'nested_field'
        else
          field_hash = Hash(@field_details[:levels].detect { |field| field[:level] == level })
          return field_hash if field_hash.blank?

          field_hash[:field_type] = 'nested_child'
        end
        field_hash[:choices] = @choices_by_level[:"level#{level}"]
        field_hash
      end

      def group_choices_by_level
        choices_hash = { level1: [], level2: [], level3: [] }
        position_counter = { level1: 1, level2: 1, level3: 1 }
        choices = Array(@field_details[:choices])

        Array(choices).each { |choice| add_choice_to_level(choice, :level1, choices_hash, position_counter, @field_details[:virtual_id], :field) }
        choices_hash
      end

      def add_choice_to_level(choice, level, choices_hash, position_counter, parent_id, parent_type)
        choice_clone = choice.dup
        if choice_clone['_destroy'] == 1
          choice_clone['position'] = choice_clone['position']
        else
          choice_clone['position'] = position_counter[level]
          position_counter[level] += 1
        end
        choice_clone['parent_id'] = parent_id
        choice_clone['parent_type'] = parent_type

        nested = choice_clone['nested_options']
        choice_clone['dependent_ids'] = { 'choice' => dependent_choice_ids(nested) }
        choices_hash[level] << choice_clone

        return if nested.blank?

        next_level = case level
        when :level1 then :level2
        when :level2 then :level3
        else return
        end
        Array(nested).each { |nested_choice| add_choice_to_level(nested_choice, next_level, choices_hash, position_counter, choice_clone['virtual_id'], :choice) }
      end

      def dependent_choice_ids(nested_options)
        return [] if nested_options.blank?

        Array(nested_options).map { |opt| (opt['virtual_id'] || opt['id']).to_s }.reject(&:blank?)
      end
    end
  end
end
