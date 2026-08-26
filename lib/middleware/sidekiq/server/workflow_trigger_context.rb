# frozen_string_literal: true
# WORKFLOW_SYSTEM_TRIGGER
module Middleware
  module Sidekiq
    module Server
      class WorkflowTriggerContext
        def call(worker, msg, queue)
          if Middleware::Sidekiq::Client::WorkflowTriggerContext::EVENT_WORKFLOW_QUEUES.include?(queue) || Middleware::Sidekiq::Client::WorkflowTriggerContext::SYSTEM_TRIGGER_WORKERS.include?(worker.class.to_s) || Middleware::Sidekiq::Client::WorkflowTriggerContext::SCHEDULE_WORKFLOW_QUEUES.include?(queue)
            # msg set from client msg[args] param enqueued from worker for orch/webreq/timer case.
            # wf_process_id one complete transaction.
            # wf_jid one worker enqueue.
            Current.wf_process_id = msg.dig('args', 0, :wf_process_id) || msg['wf_process_id']
            Current.wf_jid = msg.dig('args', 0, :wf_jid) || msg['jid'] || msg.dig('args', 0, :jid)
            Current.exec_wf_count = msg.dig('args', 0, :exec_wf_count) || msg['exec_wf_count']
          end
          yield
        end
      end
    end
  end
end
