# frozen_string_literal: true

class FederatedSearch::Datasource::Update
  def initialize(params:)
    @datasource_id = params[:datasource_id]
    @body = params[:body]
    @account = Account.current
  end

  def call
    http_call
  end

  def http_call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :put,
      url: url,
      headers: FederatedSearch::HEADERS,
      body: @body,
      handler_type: :search).call
  end

  def url
    "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{@datasource_id}"
  end
end
