# frozen_string_literal: true

module Middleware
  module Shoryuken
    module Server
      class WorkflowTriggerContext
        def initialize(options = {})
          @ignore = options.fetch(:ignore, [])
        end

        def call(worker_instance, _queue, _sqs_msg, body)
          if skip_account_middleware?(worker_instance)
            yield
          else
            msg = JSON.parse body
            if Middleware::Sidekiq::Client::WorkflowTriggerContext::EVENT_WORKFLOW_QUEUES.include?(msg['queue']) || Middleware::Sidekiq::Client::WorkflowTriggerContext::SYSTEM_TRIGGER_WORKERS.include?(msg['class']) || Middleware::Sidekiq::Client::WorkflowTriggerContext::SCHEDULE_WORKFLOW_QUEUES.include?(msg['queue'])

              # msg set from client msg[args] param enqueued from worker for orch/webreq/timer case.
              # wf_process_id one complete transaction.
              # wf_jid one worker enqueue.
              Current.wf_process_id = msg.dig('args', 0, 'wf_process_id') || msg['wf_process_id']
              Current.wf_jid = msg.dig('args', 0, 'wf_jid') || msg['jid'] || msg.dig('args', 0, 'jid')
              Current.exec_wf_count = msg.dig('args', 0, 'exec_wf_count') || msg['exec_wf_count']
            end
            yield
          end
        end

        def skip_account_middleware?(worker_instance)
          @ignore.include?(worker_instance.class.name)
        end
      end
    end
  end
end
