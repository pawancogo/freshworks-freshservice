# frozen_string_literal: true
module Ubx::ControllerMethods
  extend ActiveSupport::Concern

  included do
    skip_before_action :verify_authenticity_token, :set_current_account, :set_shard_for_payload, :check_privilege, :ensure_proper_fd_domain,
                       :check_account_state, :check_day_pass_usage_with_user_time_zone, :check_session, :load_object, :build_object, :redirect_to_workspace_selection
    before_action :login_from_basic_auth, :set_current_account, :accessible?, :valid_subscription?
  end

  def select_shard(&_block)
    begin
      shard = fetch_shard
      Sharding.admin_select_shard_of(shard.account_id) do
        yield
      end
    rescue ActiveRecord::RecordNotFound
      render 202
    end
  end

  private

  def login_from_basic_auth
    authenticate_or_request_with_http_basic do |username, password|
      password_hash = Digest::SHA2.hexdigest(password)
      username == AppConfig[:billing_subdomain][:username] && password_hash == Digest::SHA2.hexdigest(AppConfig[:billing_subdomain][:password])
    end
  end

  def api_current_user
    @current_user ||= valid_current_action? ? set_validation_current_user : set_system_user
  end

  def valid_current_action?
    %w(valid_subscription_change valid_non_recurring_addon).include?(action_name)
  end

  def set_validation_current_user
    AuthHelper.get_user_by_username(forwarded_actor_hash['email']) || set_system_user
  end

  def forwarded_actor_hash
    @forwarded_actor_hash ||= JSON.parse(request.headers['x-forwarded-actor']) rescue {}
  end

  def backward_call?
    request.headers['x-source'] == 'external'
  end

  def set_system_user
    current_account.all_users.where(user_role: 1).first
  end

  def current_account
    @current_account ||= Account.fetch_by_id(retrieve_fs_account_id)
  end

  def retrieve_fs_account_id
    @account_id ||= OrgAccount.find_by(freshid_account_id: freshid_account_id)&.account_id
  end

  def freshid_account_id
    params[:fid_account_id] || params[:fresh_id_account_id]
  end

  def accessible?
    render_request_error(:access_denied, 403) unless current_account.freshid_org_v2_enabled?
  end

  def valid_subscription?
    render_request_error(:access_denied, 403) unless subscription_present?
  end

  def fetch_shard
    raise ActiveRecord::RecordNotFound if retrieve_fs_account_id.nil?
    env['SHARD'] ||= ShardMapping.fetch_by_account_id(retrieve_fs_account_id)
  end

  def subscription_present?
    current_account&.subscription_from_cache&.ubx_subscription_id
  end
end
