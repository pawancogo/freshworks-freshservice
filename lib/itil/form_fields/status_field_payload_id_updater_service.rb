# frozen_string_literal: true

module Itil
  module FormFields
    # Updates field_details hash for formserv payload: default_status choices
    # (merge recreated/soft-deleted), custom_dropdown/nested_field choices (add id/display_id when missing).
    class StatusFieldPayloadIdUpdaterService
      def initialize(field_details:, choice_redis_key:, choices_value_to_id_map:)
        @field_details = field_details
        @choice_redis_key = choice_redis_key
        @choices_value_to_id_map = Hash(choices_value_to_id_map)
      end

      def update
        return @field_details if @field_details.blank?

        details = @field_details.dup
        merge_status_choices!(details)
        details
      end

      private

      def merge_status_choices!(field_details)
        choices = field_details[:choices]
        return if choices.blank?

        field_details[:choices] = merge_recreated_status_choices(Array(choices))

        field_details[:choices].each do |choice|
          choice['id'] ||= @choices_value_to_id_map[choice['name']]
          if choice['id'].blank?
            result = ::Field::IdGenerator.next_choice_id(::FormService::Field::Constants::CHOICE_ID_TABLE, @choice_redis_key)
            choice['virtual_id'] = result[:id]
            choice['status_id'] = result[:display_id]
          end
        end
      end

      def merge_recreated_status_choices(array)
        return array if array.blank?

        grouped = array.group_by { |entry| entry['name'] }
        seen = Set.new
        array.each_with_object([]) do |entry, result|
          st_name = entry['name']
          next if seen.include?(st_name)
          seen.add(st_name)
          result << resolve_status_entry(grouped[st_name])
        end
      end

      def resolve_status_entry(group)
        return group.first.dup if group.size == 1

        new_entry = group.find { |entry| entry['status_id'] == 0 }
        existing_entry = group.find { |entry| entry['status_id'] != 0 }
        (new_entry && existing_entry) ? merge_status_entries(new_entry, existing_entry) : group.first.dup
      end

      def merge_status_entries(new_entry, existing_entry)
        merged = Hash(new_entry.dup).stringify_keys
        merged['status_id'] = existing_entry['status_id']
        merged
      end
    end
  end
end
