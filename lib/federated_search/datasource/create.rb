# frozen_string_literal: true

class FederatedSearch::Datasource::Create
  def initialize(params:)
    @params = params
    @account = Account.current
  end

  def call
    http_call
  end

  def http_call
    FederatedSearchProxy.new(
      request_method: :post,
      url: url,
      headers: FederatedSearch::HEADERS,
      body: @params,
      handler_type: :search).call
  end

  def url
    "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources"
  end
end
