# frozen_string_literal: true

module Workflow
  module Callback
    module Processor
      class Approval < BaseWorker
        sidekiq_options queue: :workflow, retry: 0
        def perform(args)
          Rails.logger.info("Processing Callback - [Workflow::Callback::Processor::Approval], wf_process_id:: #{Current.wf_process_id}, wf_jid:: #{Current.wf_jid}, args:: #{args.inspect}")
          begin
            Workflow::Callback::Executor::Approval.new(args).resume_execution
          rescue => e
            Rails.logger.info("Callback Execution Failed - [Workflow::Callback::Processor::Approval], account_id:: #{Account.current.id} wf_process_id: #{Current.wf_process_id}, wf_jid: #{Current.wf_jid}, error: #{e.message}")
            NewRelic::Agent.notice_error(e)
          end
        end
      end
    end
  end
end
