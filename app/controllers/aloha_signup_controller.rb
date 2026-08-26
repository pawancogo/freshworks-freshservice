# frozen_string_literal: true

# Standalone signup endpoint for Aloha / FreshID-shaped payloads. Behavior mirrors
# `AccountsController#new_signup_free` (including `Signup` persistence, domain generation,
# spam checks, CRM enqueue, and error shapes) without delegating to that action.
class AlohaSignupController < Admin::AdminController
  skip_before_action :check_privilege, :verify_authenticity_token
  skip_before_action :set_current_workspace, :check_user_workspace
  skip_before_action :set_locale
  skip_before_action :set_time_zone, :set_current_account, :redirect_to_workspace_selection
  skip_before_action :check_account_state, :check_account_restriction
  skip_before_action :check_day_pass_usage
  skip_around_action :select_shard, only: [:create], raise: false
  skip_before_action :ensure_proper_protocol
  skip_before_action :determine_pod
  skip_before_action :check_session
  around_action :select_latest_shard


  before_action :validate_aloha_create_bearer_token

  def create
    account, error_message = AlohaSignup::ProcessAlohaSignup.call(
      params: params,
      request: request,
      default_locale: http_accept_language.compatible_language_from(I18n.available_locales)
    )
    Rails.logger.info("[aloha_signup#create] signup=#{account.inspect}")
    Rails.logger.info("[aloha_signup#create] signup=#{error_message.inspect}")
    if account.present? && error_message.blank?
      render_signup_success(account)
    else
      render json: { success: false, errors: error_message }, status: :unprocessable_entity
    end
  end

  def select_shard(&block)
    begin
      Sharding.select_shard_of(params[:account_id]) do
        Rails.logger.info('[aloha_signup#create]')
        Account.fetch_by_id(params[:account_id]).make_current
        yield
      end
    rescue => e
      Rails.logger.info "Error on shard select aloha fid callback #{e.backtrace.join(',')}"
      raise
    end
  end

  protected

  def authorized?
    %w[create fid_create].include?(action_name) || super
  end

  private

  def validate_aloha_create_bearer_token
    token = request.authorization.to_s.split(' ', 2).last
    if token.blank?
      Rails.logger.info('[aloha_signup#create] missing Authorization bearer token request_id')
      head :unauthorized
      return
    end
    jwt_valid = AuthHelper.validate_fid_token(token)
    Rails.logger.info('validate_aloha_create_bearer_token post jwt_valid')
    unless jwt_valid
      Rails.logger.info('validate_aloha_create_bearer_token post jwt_valid invalid')
      head :unauthorized
      return
    end
  end

  def render_signup_success(account)
    response_body = AlohaSignupResponseBlueprint.render_as_json(
      account,
      view: :signup_success,
      redirect_url: signup_complete_url(token: account.agents.first.user.perishable_token, host: account.full_domain),
      misc: params[:misc],
      locale: params[:user][:locale],
    )
    Rails.logger.info("render_signup_success response: #{response_body.to_json}")
    render json: response_body, status: :ok
  end

  def select_latest_shard(&block)
    Sharding.select_latest_shard(&block)
  end
end
