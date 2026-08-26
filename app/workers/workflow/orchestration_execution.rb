# frozen_string_literal: true

class Workflow::OrchestrationExecution < BaseWorker
  include Workflow::ExecutionWorkerMethods

  sidekiq_options queue: :workflow, retry: 0

  def perform(args)
    Rails.logger.info "Workflow::OrchestrationExecution Args - #{args.inspect}  wf_process_id - #{Current.wf_process_id} wf_jid - #{Current.wf_jid}"
    data_param = fetch_params(args[:file_key])
    response = data_param['output']['meta']
    event_response = {orchestration_listerner: :execute}
    execute_special_event(data_param, response, event_response, :orchestration, args[:wf_event_trigger_ids])
  end
end
