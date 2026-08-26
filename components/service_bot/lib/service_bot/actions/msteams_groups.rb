# frozen_string_literal: true

class ServiceBot::Actions::MsteamsGroups
  include IntegrationServices::Services::Freshconnect::Auth

  def initialize(params)
    @account = Account.current
    @group_parent_id = params[:group_parent_id]
    @tool = params[:tool]
    @act_as = params[:act_as]
  end

  def call
    http_call
  end

  def fetch
    http_call.body.with_indifferent_access.dig(:data, :items)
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

  def url
    ServiceBot::Collaboration::Constants::RETRIEVE_MS_TEAMS_GROUPS_URL
  end

  def query_params
    {
      realm: @tool || 'ms_teams',
      act_as:  @act_as || 'user',
      group_parent_id: @group_parent_id,
      type: 'PUBLIC'
    }
  end

  def jwt_payload
    {
      product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
      product_account_id: @account.id,
      exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
      is_server: true,
      user_email: User.current.try(:email)
    }
  end
end
