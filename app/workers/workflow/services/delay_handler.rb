# frozen_string_literal: true

module Workflow
  module Services
    # Handles delayed workflow job scheduling to Kairos.
    #
    # @example
    #   handler = Workflow::Services::DelayHandler.new(workflow: wf, evaluate_on: obj, meta_data: data)
    #   handler.perform
    class DelayHandler
      attr_reader :workflow, :evaluate_on, :meta_data

      def initialize(args)
        @workflow = args[:workflow]
        @evaluate_on = args[:evaluate_on]
        @meta_data = args[:meta_data]
      end

      # Schedules a job to Kairos with the provided workflow and metadata.
      #
      # @return [Object, nil] the status from KairosWrapper or nil if an error occurs
      def perform
        begin
          args = build_enqueue_args
          status = enqueue_to_kairos(args.deep_symbolize_keys)
          return status
        rescue => e
          Rails.logger.error("Exception raised while scheduling job to kairos, exception: #{e.message}")
        end
      end

      private

      def build_enqueue_args
        {
          method: 'enque_job',
          id: meta_data[:enqueue_id],
          scheduled_time: meta_data[:scheduled_time],
          partition: KairosWrapper::LOW_RPM,
          webhook_params: build_webhook_params
        }
      end

      def build_webhook_params
        {
          account_id: Account.current.id,
          mod_id: evaluate_on.id,
          mod_human_display_id: evaluate_on.human_display_id,
          mod_class: evaluate_on.class.name.freeze,
          workflow_id: workflow.id,
          workflow_ws_id: workflow.workspace_id,
          workflow_mod_type: workflow.module_type,
          node_type: meta_data[:node_type],
          wf_event_trigger_ids: Current.wf_event_trigger_ids&.to_json,
          observer_doer_id: Thread.current[:observer_doer_id],
          observer_type: Thread.current[:observer_type],
          to_invoke: meta_data[:to_invoke],
          wf_process_id: Current.wf_process_id,
          wf_jid: Current.wf_jid,
          ev_jid: Thread.current[:ev_jid],
          wf_path: Thread.current[:wf_path],
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
          total_iteration: evaluate_on.instance_variable_get(:@total_iteration),
          next_iteration: evaluate_on.instance_variable_get(:@next_iteration),
          exec_wf_count: Current.exec_wf_count
        }
      end

      def enqueue_to_kairos(args)
        begin
          retries ||= 0
          KairosWrapper.enque_job(args)
        rescue => e
          retry if (retries += 1) < 3
          raise e
        end
      end
    end
  end
end
