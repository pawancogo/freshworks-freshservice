# frozen_string_literal: true

class Freshrelease::SearchController < Search::V2::SpotlightController
  before_action :authenticate_service_token, :check_privilege
  skip_before_action :save_search_filters, only: [:tickets]
  skip_before_action :get_search_filters, only: [:tickets]
  include Freshrelease::BaseControllerMethods

  private

  def authenticate_service_token
    render json: { access_denied: true }, status: 401 and return unless request.headers['Authorization'] =~ /^Token (.*)/
    auth = AuthHelper.check_jwt_format(request.headers['Authorization'])
    jwt_valid = AuthHelper.validate_service_token(auth) if auth.present?
    render json: { access_denied: true }, status: 401 and return unless jwt_valid
    set_current_user
  end

  def set_current_user
    return unless (run_as_user = request.headers['run-as-user']).present?
    @current_user = AuthHelper.get_user_by_username(run_as_user)
    access_denied unless @current_user
    @current_user.make_current
  end
end
