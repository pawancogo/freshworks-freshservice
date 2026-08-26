# frozen_string_literal: true
# WORKFLOW_SYSTEM_TRIGGER
module Middleware
  module Sidekiq
    module Client
      class WorkflowTriggerContext
        EVENT_WORKFLOW_QUEUES = %w(workflow workflow_paid workflow_premium workflow_trial workflow_free)
        SCHEDULE_WORKFLOW_QUEUES = %w(scheduled_workflow scheduled_workflow_itil scheduled_workflow_task scheduled_workflow_cmdb)
        SYSTEM_TRIGGER_WORKERS = ["Ticket::UpdateTicketStatesSidekiq"]
        def call(worker, msg, queue, redis_pool)
          if queue.in?(EVENT_WORKFLOW_QUEUES) || SYSTEM_TRIGGER_WORKERS.include?(worker) || SCHEDULE_WORKFLOW_QUEUES.include?(queue)
            msg['wf_process_id'] = Current.wf_process_id
            msg['exec_wf_count'] = Current.exec_wf_count
          end
          yield
        end
      end
    end
  end
end
