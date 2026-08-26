# frozen_string_literal: true

class Workflow::WebrequestExecution < BaseWorker
  include Workflow::ExecutionWorkerMethods

  sidekiq_options queue: :workflow, retry: 0

  def perform(args)
    Rails.logger.info "Workflow::WebrequestExecution Args - #{args.inspect}  wf_process_id - #{Current.wf_process_id} wf_jid - #{Current.wf_jid}"
    data_param = fetch_params(args[:file_key])
    data_param['output'] = {'status_code' => data_param['response_status'], 'response_body' => data_param['response_body'].to_json, 'response_headers' => data_param['response_headers'].to_json }
    response = data_param['output']
    event_response = {web_request_response: :execute}
    execute_special_event(data_param, response, event_response, :webrequest, args[:wf_event_trigger_ids])
  end
end
