module Itil::AuthenticationSystem

  private

  def check_session
    return unless session_timeout_applicable?
    valid_session? ? extend_session : handle_session_expiry
  end

  private

  def session_timeout_applicable?
    current_account.session_timeout_enabled? && web_request?.present? && session.present?
  end

  def valid_session?
    if current_account.er_server_side_session_mgmt?
      cookies[:session_expires_at].blank? || cookies[:session_expires_at] >= Time.zone.now
    else
      current_user_session.nil? || session[:expires_at].blank? || session[:expires_at] >= Time.zone.now
    end
  end

  def handle_session_expiry
    mark_agent_unavailable
    destroy_user_session
    destroy_server_mgmt_cookies if current_account.er_server_side_session_mgmt?
    return head(:unauthorized) if request.headers['X-PJAX'] || request.format.json? || (request.xhr?)
    redirect_to Freshid::V2::UrlGenerator.freshid_logout(support_home_url, current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag) and return if freshid_logout_required?
    access_denied
  end

  def extend_session
    session[:expires_at] = Time.zone.now + current_account.session_timeout
    cookies[:session_expires_at] = session[:expires_at] if current_account.er_server_side_session_mgmt?
  end

  def destroy_server_mgmt_cookies
    cookies.delete 'session_expires_at'
  end

  def destroy_user_session
    session.delete(:expires_at)
    cookies.delete 'user_credentials'
    if current_user_session
      current_user_session.web_session = true
      current_user_session.destroy
    end
    @current_user_session = @current_user = nil
  end

  def freshid_logout_required?
    current_account.freshid_org_v2_enabled? && !is_native_mobile?
  end

  def mark_agent_unavailable
    return unless Account.current && User.current

    if !Account.current.nullify_current_login?
      enqueue_mark_agent_unavailable if Account.current.features_included?(:round_robin) && User.current.agent? && User.current.agent.available?
    else
      enqueue_mark_agent_unavailable if update_login_time_for_rr
    end
  end

  def enqueue_mark_agent_unavailable
    SidekiqWorker.enqueue(Helpdesk::ToggleAgentFromAllGroups, { account_id: Account.current.id, user_id: User.current.id, add_to_rr_redis: false })
  end

  def update_login_time_for_rr
    login_time = User.current.current_login_at
    return false unless RequestStore[:web_request].present? && login_time.present?
    # unreached for second consecutive logout request and hence cannot update the user attributes
    User.current.current_login_at = nil
    User.current.last_login_at = login_time
    true
  end
end
