# frozen_string_literal: true

module Workflow
  module Service
    class ContextCleanupHelper
      include Workflow::FunctionalDataUtil
      def initialize(evaluate_on)
        @evaluate_on = evaluate_on
      end

      def clear_context_data_for_workflow(workflow)
        Rails.logger.info("Clearing context data for workflow #{workflow.id} on #{@evaluate_on.id}")
        tracker = Workflow::ExecutionJobTracker.new(@evaluate_on, workflow.id, { tracker_method: :clear_context_data })
        file_name = CONTEXT_DATA_FILE_NAME % { job_id: tracker.load_job_id }
        begin
          CloudAdapter::Storage.delete(file_name, S3_CONFIG[:bucket])
        rescue EOFError => e
          Rails.logger.info("Account: #{Account.current.id} EOFError on delete_object for #{file_name}, error: #{e.inspect}")
        ensure
          tracker.clear_job_id
        end
      end

      def clear_context_data_for_subflow(workflow)
        Rails.logger.info("Clearing context data for subflow #{workflow.id} on #{@evaluate_on.id}")
        raise Workflow::Exceptions::Subflow::SubflowNodeIdNotFound.new("workflow: #{workflow.id}, evaluate_on: #{@evaluate_on.id}") unless @evaluate_on.instance_variable_get(:@subflow_node_id)
        tracker = Workflow::ExecutionJobTracker.new(@evaluate_on, workflow.id, { tracker_method: :clear_context_data })
        file_name = CONTEXT_DATA_SUBFLOW_FILE_NAME % {
          evaluate_on_id: @evaluate_on.id,
          job_id: tracker.load_job_id,
          subflow_node_id: @evaluate_on.instance_variable_get(:@subflow_node_id),
          iteration: @evaluate_on.instance_variable_get(:@current_iteration).to_i
        }
        begin
          CloudAdapter::Storage.delete(file_name, S3_CONFIG[:bucket])
        rescue EOFError => e
          Rails.logger.info("Account: #{Account.current.id} EOFError on delete_object for #{file_name}, error: #{e.inspect}")
        ensure
          tracker.clear_job_id
        end
      end
    end
  end
end
