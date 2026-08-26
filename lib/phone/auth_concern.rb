module Phone::AuthConcern#used in both api v1 & v2 controllers
  extend ActiveSupport::Concern

  include Freshcaller::Auth

  TOKEN_REGEX = /token=(.*)/

  included do
    skip_before_action :check_account_state#mainly for phone/webhooks#delete_account
    skip_before_action :check_day_pass_usage, raise: false
    skip_before_action :check_session
  end

  private

  def check_privilege
    access_denied and return if request.headers['Authorization'].blank?
    api_current_user
  end

  def api_current_user
    return @current_user if defined?(@current_user) && @current_user.present?
    authenticate_jwt_request
  end

  def authenticate_jwt_request
    auth_secret = request.headers['Authorization']
    auth_secret = auth_secret.match(TOKEN_REGEX)
    auth_secret = auth_secret[1].strip if !auth_secret.nil? and auth_secret.length > 1
    payload = verify(auth_secret)
    access_denied and return if payload.blank? || (payload['agent_email'].blank? && payload['api_key'].blank?)
    fetch_user_from_payload(payload)
  end

  def fetch_user_from_payload(payload)
    user = payload['agent_email'].present? ? current_account.technicians.find_by(email: payload['agent_email'])
                      : current_account.all_users.find_by(single_access_token: payload['api_key'])
    access_denied and return unless user.present?
    @current_user =  user.make_current
  end

  def access_denied
    if params[:version].eql?('private')#differentiating api V2 from v1, as auth_concern can only be called thru private api's(api/_/)
      render_request_error :access_denied, 403
    else
      render json: { access_denied: true }
    end
  end

end
