# frozen_string_literal: true
module Va
  module Handlers
    class JsonListArray < RuleEngine::Handlers::RuleHandler
      private

      def filter_query_any_of
        conditions = value.map do |val|
          " JSON_CONTAINS(#{condition.db_column}->'$.data', '[\"#{val}\"]') "
        end
        [(conditions.size > 1) ? " ( #{conditions.join(' OR ')} ) " : conditions[0]]
      end

      def filter_query_none_of
        conditions = value.map do |val|
          " JSON_SEARCH(#{condition.db_column}->'$.data', 'one', '#{val}') IS NULL "
        end
        [(conditions.size > 1) ? " ( #{conditions.join(' AND ')} ) " : conditions[0]]
      end
    end
  end
end
