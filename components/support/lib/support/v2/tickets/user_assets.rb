# frozen_string_literal: true
class Support::V2::Tickets::UserAssets
  include SupportCisMethods

  attr_reader :params, :request

  def initialize(params, request)
    @params = params
    @request = request
    @current_account = Account.current
    @current_user = User.current
  end

  def call
    requester_assets_response('ticket')
  end
end
