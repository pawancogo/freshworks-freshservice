# frozen_string_literal: true

module Va
  module Evaluators
    class TaskFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Usage :
      # evaluate_on = Helpdesk::Ticket.last
      # evaluator = Va::Evaluators::NodeEvaluatorOrchestrator.new(nil, nil, evaluate_on, nil, nil)
      # result = evaluator.evaluate(:task_fields, [{"name": "id", "operator": "includes", "parent_value" => "ticket_fields", "value" => "status"}], {}, ["status"])

      def fetch_fields(field_names, filter_condition = nil)
        Rails.logger.info "[TASK_FIELD_EVALUATOR] fetching fields for field_names: #{field_names}"
        return [] if field_names.blank? || evaluate_on.blank?
        account = Account.current
        workspace = Workspace.current
        begin
          cached_fields = fetch_cached_fields(account)
          Rails.logger.info "[TASK_FIELD_EVALUATOR] cached_fields: #{cached_fields}"
          return [] if cached_fields.blank?
          process_field_names(field_names, cached_fields, workspace)
        rescue StandardError => e
          Rails.logger.error "Failed to fetch task fields: #{e.message}"
          []
        end
      end

      private

      def fetch_cached_fields(account)
        Rails.logger.info "[TASK_FIELD_EVALUATOR] fetching cached fields for account: #{account}"
        account.task_fields_from_cache(determine_evaluate_type(evaluate_on.taskable))
      end

      def process_field_names(field_names, cached_fields, workspace)
        Rails.logger.info "[TASK_FIELD_EVALUATOR] processing field names for field_names: #{field_names} and cached_fields: #{cached_fields} and workspace: #{workspace}"
        field_names.filter_map do |field_name|
          next if field_name.blank?
          cached_field = cached_fields.find { |field| field.name.to_s == field_name.to_s }
          Rails.logger.info "[TASK_FIELD_EVALUATOR] cached field: #{cached_field}"
          next unless cached_field
          choices = cached_field.choices_hash(false, workspace).map { |k, v| [v.to_s, k.to_i] }
          Rails.logger.info "[TASK_FIELD_EVALUATOR] choices: #{choices}"
          [cached_field, choices]
        end
      end
    end
  end
end
