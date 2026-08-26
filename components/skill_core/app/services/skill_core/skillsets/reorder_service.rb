# frozen_string_literal: true

module SkillCore
  module Skillsets
    class ReorderService
      attr_reader :workspace

      def initialize(workspace: ::Workspace.current)
        @workspace = workspace
      end

      # Order priority:
      #   1. Active skillsets (sorted A-Z by name)
      #   2. Default skillset ("Others")
      #   3. Archived skillsets (sorted A-Z by name)
      def call
        reorder_sql_query = ActiveRecord::Base.sanitize_sql_array([reorder_sql, *reorder_params])
        ActiveRecord::Base.connection.execute(reorder_sql_query)
      rescue => err
        log_error(err)
      end

      private

      def reorder_sql
        <<~SQL.squish
          UPDATE skillsets s
            JOIN (
              SELECT
                id,
                ROW_NUMBER() OVER (
                  ORDER BY
                    CASE
                      WHEN state = ? AND `default` != 1 THEN 1
                      WHEN `default` = 1 THEN 2
                      WHEN state = ? THEN 3
                      ELSE 4
                    END,
                    name ASC,
                    id ASC
                ) AS new_position
              FROM skillsets
              WHERE account_id = ?
                AND workspace_id = ?
                AND status = ?
                AND state <> ?
            ) ranked ON s.id = ranked.id
            SET s.position = ranked.new_position;
        SQL
      end

      def reorder_params
        [
          SkillCore::Skillsets::Constants::STATE[:active],
          SkillCore::Skillsets::Constants::STATE[:archived],
          workspace.account_id,
          workspace.display_id,
          SkillCore::Skillsets::Constants::STATUS[:published],
          SkillCore::Skillsets::Constants::STATE[:deleted]
        ]
      end

      def log_error(err)
        TaggedLogWriter.error(
          msg: "Error while reordering position of skillsets for workspace: #{workspace.id}, account_id: #{workspace.account_id} - Message: #{err.message} - Backtrace: #{err.backtrace.join("\n")}",
          tag: 'SKILLSET-REORDER'
        )
      end
    end
  end
end
