# frozen_string_literal: true

module DocumentGenerator
  module Services
    class AutoSuggest < ApplicationService
      attr_reader :workspace_ids, :query, :limit, :include_deleted

      DEFAULT_LIMIT = 10
      MIN_LIMIT = 1
      MAX_LIMIT = 100
      MAX_TOKENS = 10
      MIN_TOKEN_LENGTH = 1

      def initialize(workspace_ids:, query:, limit: DEFAULT_LIMIT, include_deleted: false)
        @workspace_ids = workspace_ids
        @query = query
        @limit = limit.to_i.clamp(MIN_LIMIT, MAX_LIMIT)
        @include_deleted = include_deleted
      end

      def call
        tokens = tokenize(query)
        return Result.success(records: []) if tokens.empty? || workspace_ids.empty?

        scope = DocumentTemplate.includes(workspace: :workspace_logo).where(workspace_id: workspace_ids)
        scope = scope.where(deleted: false) unless include_deleted

        conditions = tokens.map { 'name LIKE ?' }
        values = tokens.map { |token| "#{token}%" }

        records = scope.where(conditions.join(' OR '), *values)
                       .limit(limit)
                       .order('name ASC')

        Result.success(records: records)
      rescue StandardError => e
        Result::ErrorHandler.call(e, silent: true)
      end

      private

      def tokenize(query)
        return [] if query.blank?

        query.downcase
             .split(' ')
             .map { |t| ActiveRecord::Base.sanitize_sql_like(t) }
             .reject { |t| t.blank? || t.length < MIN_TOKEN_LENGTH }
             .uniq
             .first(MAX_TOKENS)
      end
    end
  end
end
