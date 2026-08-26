# frozen_string_literal: true
module Workflow
  module Executors
    class BaseExecutor
      include Workflow::FunctionalNodesUtil
      include Workflow::CommonMethods::Base
      include Va::Util
      include Concerns::WorkflowNodeLogging
      include Workflow::Evaluators::Helpers

      attr_reader :node, :evaluate_on, :workflow, :doer, :flow_root, :current_node, :context_manager

      delegate :workflow_id, :id, to: :flow_root
      def initialize(options = {})
        @flow_root = options[:flow_root]
        @current_node = options[:current_node]
        @evaluate_on = options[:evaluate_on]
        @workflow = options[:workflow]
        @doer = options[:doer]
        @context_manager = options[:context_manager]
        @execution_job_id = context_manager.instance_variable_get(:@execution_job_id)
        @action_failed = context_manager.instance_variable_get(:@action_failed)
        @actions_performed = context_manager.instance_variable_get(:@actions_performed)
        @node = flow_root.nodes.find_by(wf_node: current_node.to_i)
        raise_record_not_found if node.nil?
      end

      def call
        log_infos("Started execution, flow_root: #{flow_root.id}")
        ::Utils::TaggedLogger.info("Executing #{self.class.name} node = #{current_node} | flow_root = #{flow_root.id} | workflow = #{workflow.id}", self.class.name, @execution_job_id, sout: 1)
        result = execute_child_call
        handle_context_manager_calls
        result
      end

      def next_node(current_node = @current_node)
        flow_root.flow[current_node]
      end

      def context_data(file_name)
        return evaluate_on.instance_variable_get(:@special_node_context) if !evaluate_on.instance_variable_get(:@special_node_context).nil?

        log_infos("Loading context from file: #{file_name}")
        @special_node_context = begin
          Marshal.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
        rescue Aws::S3::Errors::NoSuchKey => ex
          NewRelic::Agent.notice_error(ex)
          Rails.logger.info("read_context_data_NoSuchKey #{file_name} error: #{ex.inspect}")
          log_infos("Context file not found: #{file_name}")
          {}
        rescue => e
          Rails.logger.info("read_context_data_exception #{file_name} error: #{e.inspect}")
          log_infos("Context load error: #{file_name}, error: #{e.message}")
          JSON.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
        end
        evaluate_on.instance_variable_set(:@special_node_context, @special_node_context)
      end

      def node_type(curr_node)
        Workflow::WORKFLOW_CONSTANTS.each do |key, val_range|
          return key if val_range.cover? curr_node.to_i
        end
      end

      private

      def log_infos(message)
        ::Utils::TaggedLogger.info(message, get_wf_type, workflow.id, flow_root.id, current_node, evaluate_on.id, sdt: true)
      end

      def get_wf_type
        workflow.subflow? ? 'SUBFLOW_EXECUTION' : 'WORKFLOW_EXECUTION'
      end

      def handle_context_manager_calls
        context_manager.instance_variable_set(:@action_failed, @action_failed)
        context_manager.instance_variable_set(:@actions_performed, @actions_performed)
      end

      def raise_record_not_found
        node_type = flow_root.send(:node_type, current_node.to_i).to_s.capitalize
        exception_module = "Workflow::Exceptions::#{node_type}".constantize
        exception_class = exception_module.const_get(:NotFoundError)
        raise exception_class.new("flow_root: #{flow_root.id}, self: #{flow_root.class.to_s}, workflow: #{workflow.id}, jid: #{Current.wf_jid}")
      end
    end
  end
end
