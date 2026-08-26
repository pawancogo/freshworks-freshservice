# frozen_string_literal: true
class Integrations::WorkflowmaxWorker < BaseWorker
  sidekiq_options queue: :workflowmax_Worker

  def perform(args)
    begin
      account = Account.fetch_by_id(args[:acc_id])
      installed_app = account.installed_applications.with_name('workflow_max').first
      return if installed_app.nil?
      integrated_resources = installed_app.integrated_resources
      unless integrated_resources.nil?
        integrated_resources.each do |integrated_resource|
          uuid = find_uuid_id(integrated_resource, installed_app)
          unless uuid.nil?
            integrated_resource.remote_integratable_id = uuid
            integrated_resource.save!
          end
        end
      end
    rescue => error
      NewRelic::Agent.notice_error(error, {account_id: account.id})
    end
  end

  private

  def find_uuid_id(integrated_resource, installed_app)
    field_data = {
      method: 'get',
      domain: 'https://api.workflowmax.com',
      rest_url: "time.api/get/#{integrated_resource.remote_integratable_id}?uuidMode=transition&apiKey=#{installed_app.configs[:inputs][:api_key]}&accountKey=#{installed_app.configs[:inputs][:account_key]}"
    }
    res_data = make_rest_call(field_data)
    res = JSON.parse(res_data[:text])
    unless res['Response']['Status'] == 'OK'
      Rails.logger.error("Workflowmax time entry error account_id:#{integrated_resource.account.id} integrated_resource: #{integrated_resource.id} response:#{res["Response"]}")
      return
    end
    return res['Response']['Time']['UUID']
  end

  def make_rest_call(params, request = nil)
    http_request_proxy = HttpRequestProxy.new
    http_request_proxy.fetch(params, request)
  end
end
