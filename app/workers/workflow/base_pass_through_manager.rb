# frozen_string_literal: true
module Workflow
  class BasePassThroughManager
    include Va::EmailHelperMethods
    include Workflow::FunctionalNodesUtil

    attr_reader :flow_root, :workflow, :evaluate_on, :doer, :execution_job_id

    def initialize(flow_root:, workflow:, evaluate_on:, doer: nil, execution_job_id: nil)
      @flow_root = flow_root
      @workflow = workflow
      @evaluate_on = evaluate_on
      @doer = doer
      @execution_job_id = execution_job_id
    end

    protected

    def resolve_placeholders(act_on, content)
      begin
        @render_hash ||= get_render_hash(act_on, content)
        Liquid::TemplateWrapper.parse(content).render(@render_hash)
      rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
        ie = Workflow::Exceptions::Common::LiquidError.new("class: #{ex.class} message: #{ex.message}")
        ie.set_backtrace(ex.backtrace)
        NewRelic::Agent.notice_error(ie)
        Rails.logger.info("Exception raised while liquid parsing - substitute_placeholders, error_message: #{ex.message}, error_class: #{ex.class}")
        ''
      end
    end

    def collect_trigger_event_data
      trigger_event_data = {
        event_id: flow_root.id,
        current_node: current_node.to_i,
        flow_root_class: flow_root.class.name,
        current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i,
        total_iteration: evaluate_on.instance_variable_get(:@total_iteration).to_i
      }

      BaseRedis.set_key(get_trigger_event_data_key, trigger_event_data.to_json)
    end

    def get_trigger_event_data_key
      Itil::RedisKeys::TRIGGER_EVENT_DATA % {
        execution_job_id: execution_job_id,
        evaluate_on_id: evaluate_on.id,
        subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
        current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    end

    def cleanup_trigger_event_data
      log_infos('cleanup_trigger_event_data')
      BaseRedis.remove_key(get_trigger_event_data_key)
    end

    def log_execution_info(message)
      Rails.logger.info "#{self.class.name}: #{message}"
    end

    def log_execution_error(error)
      Rails.logger.error "#{self.class.name}: #{error.message}"
    end

    def log_infos(message)
      ::Utils::TaggedLogger.info(message, 'SUBFLOW_PASS_THROUGH_MANAGER', workflow.id, flow_root.id, current_node, evaluate_on.id, sdt: true)
    end
  end
end
