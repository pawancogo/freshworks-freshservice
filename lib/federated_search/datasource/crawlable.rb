# frozen_string_literal: true

class FederatedSearch::Datasource::Crawlable
  def initialize(params)
    @datasource_id = params[:datasource_id]
    @account = Account.current
    @skip_token = params[:skip_token]
  end

  def call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :get,
      url: url,
      headers: FederatedSearch::HEADERS,
      params: params,
      handler_type: :search
    ).call
  end

  def url
    "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{@datasource_id}/crawlable"
  end

  def params
    { skip_token: @skip_token }
  end
end
