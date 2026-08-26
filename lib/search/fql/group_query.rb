# frozen_string_literal: true
module Search
  class Fql
    class GroupQuery < GenericQuery
      def initialize(key:, values:)
        super(key: key, values: values, all_ids:Account.current.groups_from_cache.map(&:id))
      end

      private

      def restricted_values
        # Ensure null case handled in case of group_id
        all_ids = (@key.to_s == 'group_id') ? [0] + @all_ids : @all_ids
        @_restricted_values ||= all_ids - @values
      end
    end
  end
end
