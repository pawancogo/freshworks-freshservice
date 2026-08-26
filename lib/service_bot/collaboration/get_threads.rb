# frozen_string_literal: true
class ServiceBot::Collaboration::GetThreads
  include IntegrationServices::Services::Freshconnect::Auth
  include ServiceBot::Collaboration::Utils
  include ServiceBot::Collaboration::GetThreadsReconcilation
  def initialize(params)
    @account = Account.current
    @context = params[:context]
    @context_id = params[:context_id]
    @tool = params[:tool]
  end

  def call
    if context_item.collabs.present?
      @response = http_call
      return @response unless @response.success?
      reconciled_response
    else
        Faraday::Response.new(status: :ok, body: { 'data': [] })
    end
  end

  private

  def http_call
    VirtualAgent::FreshconnectProxy.new(
      request_method: :get,
      url: url,
      headers: headers,
      params: query_params,
      handler_type: :freshconnect).call
  end

  def reconciled_response
    if @response.body.is_a?(Hash) && @response.body.dig(ServiceBot::Collaboration::Constants::RESPONSE_DATA, ServiceBot::Collaboration::Constants::RESPONSE_ITEMS).present?
      @response.body[ServiceBot::Collaboration::Constants::RESPONSE_DATA][ServiceBot::Collaboration::Constants::RESPONSE_ITEMS] = data_reconcilation(collab_threads, collab_entries)
    else
      data_reconcilation(collab_threads, collab_entries)
    end
    @response
  end

  def url
    ServiceBot::Collaboration::Constants::COLLAB_THREADS
  end

  def query_params
    {
      realm: @tool,
      include: ServiceBot::Collaboration::Constants::QUERY_PARAMS_INCLUDE
    }
  end

  def jwt_payload
    {
      product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
      product_account_id: @account.id,
      context_id: @context_id,
      context_type: @context.singularize,
      user_email: User.current.email,
      exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
      is_server: true
    }
  end

  def collab_entries
    @_collab_entries ||= context_item.collabs.send(@tool)
  end

  def collab_threads
    @response.body.is_a?(Hash) ? @response.body.dig(ServiceBot::Collaboration::Constants::RESPONSE_DATA, ServiceBot::Collaboration::Constants::RESPONSE_ITEMS) : []
  end
end
