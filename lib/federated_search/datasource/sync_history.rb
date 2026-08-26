# frozen_string_literal: true

class FederatedSearch::Datasource::SyncHistory
  def initialize(params)
    @datasource_id = params[:datasource_id]
    @account = Account.current
  end

  def call
    http_call.body.with_indifferent_access[:results]
  end

  def http_call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :get,
      url: url,
      headers: FederatedSearch::HEADERS,
      handler_type: :search).call
  end

  def url
    "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{@datasource_id}/history"
  end
end
