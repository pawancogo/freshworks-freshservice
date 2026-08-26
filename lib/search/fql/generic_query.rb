# frozen_string_literal: true

module Search
  class Fql
    class GenericQuery
      ES_MAX_IDS_IN_CHUNKS = 250

      # Initializes a new GenericQuery for FQL.
      # @param [String, Symbol] key The FQL key to query.
      # @param [Array<Integer>] values The values for the key.
      # @param [Array<Integer>] all_ids All possible IDs for the key.
      # @param [String] null_value The value representing null (default: 'null').
      def initialize(key:, values:, all_ids:, null_value: 'null')
        @key = key
        @values = values
        @all_ids = all_ids
        @null_value = null_value
      end

      # Builds the FQL condition string based on the values and all_ids.
      # Handles chunking, negation, and empty cases.
      # @return [String] The FQL query string.
      # Uses IN condition e.g. if key=group_id (group_id:1,2,3), If values array size is less than half of total groups.
      # Fix for OR OR condition takes more space that leads to 8KB size limitation error in ES. So not using it.
      def build_condition
        case
        when @values.blank?
          Search::Fql.new(@key, -1).to_s
        when size_within_limit?
          process_in_chunks(@key, @values)&.to_s
        when restricted_values.blank?
          Search::Fql.new(reverse_key, -1).to_s
        else
          # Uses NOT IN condition e.g. (-group_id:7,8,9), If restricted group ids size is less than half of total groups.
          reverse_fql_query
        end
      end

      private

      # Splits values into chunks and builds the FQL query.
      # @param [String, Symbol] key The FQL key.
      # @param [Array<Integer>] values The values to chunk.
      # @return [Search::Fql] The FQL object.
      # ES supports only 256 ids inside IN condition. if group id exceeds that number, we are sending remaining ids
      # using OR condition. Eg. group_id: 1,2,3...250 OR group_id:251,252...500 OR group_id:501,502
      def process_in_chunks(key, values)
        values.each_slice(ES_MAX_IDS_IN_CHUNKS) do |ids|
          defined?(@fql) ? append_condition(key, ids) : @fql = Search::Fql.new(key, ids)
        end
        @fql
      end

      # Appends an OR or AND condition to the FQL query based on key polarity.
      # @param [String, Symbol] key The FQL key.
      # @param [Array<Integer>] ids The IDs to append.
      def append_condition(key, ids)
        positive_key?(key: key) ? @fql.or(key, ids) : @fql.and(key, ids)
      end

      # Checks if the number of values is within the allowed chunk size.
      # @return [Boolean]
      def size_within_limit?
        @values.size * 2 <= @all_ids.size
      end

      # Returns the set of IDs not included in the values.
      # @return [Array<Integer>]
      def restricted_values
        @_restricted_values ||= @all_ids - @values
      end

      # Builds a negated FQL query for restricted values.
      # @return [String] The negated FQL query string.
      def reverse_fql_query
        fql = process_in_chunks(reverse_key, restricted_values)
        fql.and(reverse_key, @null_value) if restricted_values.include?(0)
        fql.to_s
      end

      # Determines if the key is positive (not negated).
      # @param [String, Symbol] key The FQL key.
      # @return [Boolean]
      def positive_key?(key: @key)
        !key.to_s.start_with?('-')
      end

      # Returns the negated or positive version of the key.
      # @return [String]
      def reverse_key
        @_reverse_key ||= positive_key? ? "-#{@key}" : @key.to_s.sub('-', '')
      end
    end
  end
end
