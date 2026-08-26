# frozen_string_literal: true
module ApplicationConcern
  extend ActiveSupport::Concern
  include ::RenderRequestConcern
  include Mobile::Constants

  included do
    before_action :set_default_locale, :clear_thread_data, :store_controller_path_and_action
  end

  PRIVATE_NAMESPACE = "api/_/"
  CHANNEL_NAMESPACE = '/api/channel/'.freeze # used in channel (say slack) integration
  CHANNEL_PRIVATE_NAMESPACE = '/api/_/channel'.freeze # private channel API (same JWT enforcement as CHANNEL_NAMESPACE)
  LOG_HEADERS = %w(Authorization x-mkp-source x-fw-client-id).freeze # Only add the headers at the end
  # Adding this constant to set current workspace for endpoints which are routed to API v2 controller
  GLOBAL_MODULES = ["/admin/vendor_fields", "admin/application_fields", "/admin/saas_management", "/admin/purchase_order_fields", "/admin/freshrelease", "/admin/orchestration_center", "admin/freshdesk", "admin/marketplace/gallery", "admin/ticket_field_suggester", "admin/cloud-management", "admin/phone", "/admin/chat", "admin/project-management", "admin/roles", "admin/workload-management", "admin/time_sheet_fields", "admin/collaborate", "admin/connector-apps", "admin/catalog/items", "admin/catalog/categories", "admin/journey-configs"]
  API_V1_URL_REGEX = %r{^(?!.*api\/v2)(?!.*api\/_)}
  MIGRATION_HEADER = 'X-FW-Partner-Migration'
  MIGRATION_STATIC_TOKENS = PARTNER_MIGRATION_CONFIG.values

  private

  def persist_user_agent
    Thread.current[:http_user_agent] = request.env['HTTP_USER_AGENT']
    wf_event_trigger_ids = request.env['HTTP_AUTOMATOR_EVENT']
    Current.wf_event_trigger_ids = JSON.parse(wf_event_trigger_ids) if wf_event_trigger_ids.present?
    Current.wf_process_id = request.env['HTTP_WF_PROCESS_ID']
  end

  def append_info_to_payload(payload)
    super
    payload[:domain] = request.env['HTTP_HOST']
    payload[:ip] = Thread.current[:client_ip]
    payload[:url] = request.url
    payload[:server_ip] = PodConfig['POD_IP']
    payload[:account_id] = Account.current ? Account.current.id : ""
    payload[:user_id]    = (Account.current && User.current) ? User.current.id : ""
    payload[:shard_name] = Thread.current[:shard_name_payload]
    payload[:uuid] = Thread.current[:message_uuid]
    payload[:traceparent] = request.env['HTTP_TRACEPARENT']
    payload[:headers_bitmask_sum] = log_headers_bitmask_sum if Current.api_v1 || log_v2_requests_from_mkp?
    payload[:from_wf] = req_from_wf? ? '1' : '0'
    payload[:api_v1_blk] = '1' if Thread.current[:api_v1_blk]

    # Validate if the user agent is in the supported list
    mobile_user_agent = Mobile::Constants::INDEXED_SUPPORTED_MOBILE_AGENTS.index(request.env['HTTP_USER_AGENT'])
    payload[:mua] = mobile_user_agent if mobile_user_agent
  end

  def set_shard_for_payload  # For log
    if Thread.current[:shard_selection]
      Thread.current[:shard_name_payload] = Thread.current[:shard_selection].shard
    end
  end

  def set_client_ip
    Thread.current[:client_ip] = request.env['CLIENT_IP']
  end

  def clear_thread_data
    Thread.current[:client_ip] = nil
    Thread.current[:shard_name_payload] = nil
    Thread.current[:account] = nil
    Thread.current[:portal] = nil
    Thread.current[:user] = nil
    Thread.current[:message_uuid] = nil
    Thread.current[:custom_labels] = nil
    Thread.current[:custom_request_store] = nil
    Thread.current[:original_user_rec] = nil
    ActionMailer::Base.unset_email_config
    Thread.current[:workspace] = nil
    Thread.current[:api_v1_blk] = nil
  end

  def set_account_cookies
    if Account.current
      unless current_account.subscription_from_cache.active?
        cookies[HashedData::STATE] = HashedData::STATES[current_account.subscription_from_cache.state]
      else
        plan_id = current_account.subscription_from_cache.subscription_plan_id
        case
        when [1, 2, 7, 11].include?(plan_id)
          cookies[HashedData::STATE] = HashedData::STATES["blossom"]
        when [3, 8, 12].include?(plan_id)
          cookies[HashedData::STATE] = HashedData::STATES["garden"]
        when [4, 9, 13].include?(plan_id)
          cookies[HashedData::STATE] = HashedData::STATES["estate"]
        when [6, 10, 14].include?(plan_id)
          cookies[HashedData::STATE] = HashedData::STATES["forest"]
        end
      end

      mrr = current_account.subscription_from_cache.cmrr
      case
      when mrr < 3000
        cookies[HashedData::MRR] = HashedData::MRR_RANGE['below3k']
      when mrr > 5000
        cookies[HashedData::MRR] = HashedData::MRR_RANGE['above5k']
      else
        cookies[HashedData::MRR] = HashedData::MRR_RANGE['between3kto5k']
      end
    end
    if Thread.current[:shard_name_payload]
      cookies[HashedData::SHARD] = HashedData::SHARDS[PodConfig['CURRENT_POD']][Thread.current[:shard_name_payload]]
    end
  end

  def set_msg_id
    Thread.current[:message_uuid] = request.try(:uuid)
  end

  def store_controller_path_and_action
    Thread.current[:controller_path] = "#{params['controller']}.#{params['action']}"
  end

  def determine_pod
    shard = fetch_shard
    return if shard.nil? or shard.pod_info.blank?
    if shard.pod_info != PodConfig['CURRENT_POD']
      redirect_to_pod(shard)
    end
  end

  def redirect_to_pod(shard)
    Rails.logger.debug "Request URL: #{request.url}"
    # redirect to the correct POD using Nginx specific redirect headers.
    redirect_url = "/pod_redirect/#{shard.pod_info}" # Should match with the location directive in Nginx Proxy
    Rails.logger.debug "Redirecting to the correct POD. Redirect URL is #{redirect_url}"
    response.headers['X-Accel-Redirect'] = redirect_url
    response.headers['X-Accel-Buffering'] = 'off'
    redirect_to redirect_url
  end

  def select_shard(&block)
    shard = fetch_shard

    if shard.nil?
      raise ShardNotFound
    elsif !shard.ok?
      raise DomainNotReady
    else
      Sharding.run_on_shard(shard.shard_name, &block)
    end
  end

  def fetch_shard
    env['SHARD'] ||= ShardMapping.lookup_with_domain(request_host)
  end

  def run_on_replica(&block)
    Sharding.run_on_replica(&block)
  end

  # To be used by both application and api_application controller for checking session.
  def web_request?
    request.cookies["_itildesk_session"]
  end

  def set_default_locale
    I18n.locale = I18n.default_locale
  end

  def us_pod?
    PodConfig["CURRENT_POD"].eql?(PodConfig["GLOBAL_POD"])
  end

  def partner_migration?
    @partner_migration ||= begin
      return false unless request.headers.key?(MIGRATION_HEADER) # Other API calls
      token = request.headers[MIGRATION_HEADER].to_s.strip
      return true if MIGRATION_STATIC_TOKENS.include?(token) || Account.current.partner_migrations_from_cache.exists?(token: token)
      render_request_error(:invalid_migration_token, 401) and return false
    rescue => e
      Rails.logger.error "Error while checking partner migration: #{e.message} : #{e.backtrace}"
      false
    end
  end

  def bulk_api?
    # Dynamically checks against supported bulk import entities configured in BulkImportJob
    # To add new entities, update BulkImportJob::ENTITY_API_PATHS
    bulk_api_path = request.fullpath.match(%r{api/v2/(\w+)/bulk})
    return false unless bulk_api_path
    entity_path = bulk_api_path[1]
    BulkImportJob.supported_bulk_api_paths.include?(entity_path)
  end

  def private_api?
    return Current.private_api? unless Current.private_api?.nil?
    Current.private_api = request.fullpath.include?(PRIVATE_NAMESPACE)
  end

  def log_headers_bitmask_sum
    bitmask_sum = 0
    LOG_HEADERS.each_with_index { |header, index|  bitmask_sum |= 2**index if request.headers[header] }
    bitmask_sum
  end

  # redirecting to questionnaire page as questionnaire component is used in the client side for workspace selection
  def redirect_to_workspace_selection
    redirect_to Admin::GettingStartedHelper::GET_STARTED_URL
  end

  # todo: 3 cohorts of accounts to be handled here when cleanup, last cohort is handled now.
  # 1. Non Workspace accounts.
  # 2. workspace accounts without esm essentials flag or cloudtype.
  # 3. esm essentials signup with cloud type.
  # added a check with 'single_workspace_mode' key to validate signup completion. This key is always present after primary workspace creation.
  def workspace_setup_pending?
    Account.current && current_user && Account.current.esm_cloud_type? && !excluded_onboarding_path? && !Account.current.account_additional_settings_from_cache.additional_settings.key?(:single_workspace_mode)
  end

  def excluded_onboarding_path?
    (request.path.in?(Admin::GettingStartedHelper::WS_SIGNUP_WHITELISTED_PATHS) ||
    request.path.starts_with?(Admin::GettingStartedHelper::ONBOARDING_PATH))
  end

  def set_current_workspace
    Thread.current[:workspace] = fetch_current_workspace
  end

  def set_current_workspace_mobile(workspace_id)
    workspace_id ||= Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode
    Account.current.workspaces_from_cache_by_display_ids[workspace_id].make_current if workspace_id
  end

  def global_module?
    GLOBAL_MODULES.any? { |mod| request.fullpath.include?(mod) }
  end

  def fetch_current_workspace
    if global_module?
      @current_workspace ||= begin
        workspace = Account.current.global_workspace_from_cache&.make_current
        return if workspace.nil?
        cookies['current_workspace_id'] = { value: workspace.display_id, http_only: true  }
        workspace
      end
    else
      @current_workspace ||= begin
                               ws_id = collect_workspace_id
                               if ws_id.present?
                                 workspace = Account.current.workspaces_from_cache_by_display_ids[ws_id.to_i]&.make_current
                                 return if workspace.nil?
                                 cookies['current_workspace_id'] = { value: params[:workspace_id], http_only: true }
                                 workspace
                               elsif params[:workspace_id].nil? && public_collection_request?
                                 Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]&.make_current
                               else
                                 # set_current_workspace is only called in the admin controller
                                 # We need this else part because consider user is not part of primary and global he is part of different workspace and hits admin/home directly without workspace id
                                 # In this case which will be set as as current workspace
                                 # TODO ESM: Handle for global modules paths in upcoming PR.
                                 workspaces = current_user&.user_workspaces(:view_admin).presence || current_user&.user_workspaces(:manage_tickets)
                                 if workspaces.present?
                                   workspace = workspaces.detect { |ws| ws.display_id.eql?(cookies['current_workspace_id'].presence&.to_i) }
                                   workspace ||= workspaces.detect { |ws| ws.primary.eql?(true) || ws.template_type.eql?(Workspace::TEMPLATE_TYPE[:global]) } || workspaces.first
                                   workspace&.make_current
                                   cookies['current_workspace_id'] = { value: workspace&.display_id, http_only: true }
                                   workspace
                                 end
                               end
                             end
    end
  end

  def redirect_to_ws_signup?
    !logged_in? || !current_user.privilege?(:view_admin) || (Account.current.workspaces.primary_workspace.present?)
  end

  def check_user_workspace
    access_denied if @current_workspace.nil? && !support_global_list_view?
  end

  def collect_workspace_id
    return params[:workspace_id] if params[:workspace_id].present? || public_collection_request?
    @item = account_scoper&.find_by(id: params[:id])
    @item.try(:workspace_id)
  end

  def req_from_wf?
    request.headers['Automator-Event'].present?
  end

  def headers_present?
    headers_present = LOG_HEADERS.any? { |header| request.headers[header] }
    return true if headers_present
    Rails.logger.info "MKP and Auth headers are not present, a:#{Account.current&.id}, p:#{request.path}"
    return false
  end

  def get_updated_mkp_allowlist(mkp_header_val)
    begin
      allowlist = Account.current.get_mkp_allowlist_tokens
      blocklist = Account.current.get_mkp_blocklist_tokens
      add_header_to_redis(mkp_header_val) if allowlist.exclude?(mkp_header_val) && blocklist.exclude?(mkp_header_val)
      Account.current.get_mkp_allowlist_tokens
    rescue Exception => e
      Rails.logger.error "Error while adding mkp token#{e.message} : #{e.backtrace}"
    end
  end

  def allowlist_mkp_header?(mkp_header_val = nil)
    return false if mkp_header_val.blank?
    allowlist = get_updated_mkp_allowlist(mkp_header_val) || []
    allowlist.include?(mkp_header_val)
  end

  def allowlist_token?(token = nil)
    return false if token.blank?
    BaseRedis.smembers(Redis::RedisKeys::API_V1_WHITELISTED_TOKENS).include?(token)
  end

  def add_header_to_redis(header_val)
    app_type = Account.current.get_mkp_app_type(header_val)
    return if app_type.blank?
    Account.current.add_token_to_mkp_allowlist(header_val) if app_type.eql?("marketplace")
    Account.current.add_token_to_mkp_blocklist(header_val) if app_type.eql?("custom")
    Rails.logger.info "MKP token added to config, t=#{app_type}, a=#{Account.current.id}"
  end

  def api_v1_req?(path)
    url_to_be_excluded_regex = BaseRedis.get_key(Redis::RedisKeys::URL_TO_BE_EXCLUDED_REGEX) || API_V1_URL_REGEX
    path.match?(url_to_be_excluded_regex) && ApiV1V2Mappings::FS_V1_URL.keys.find { |key| path.match?(key) }
  end

  def can_block_api_v1_request?
    false
  end

  def account_scoper
    # need to send empty activerecord association for better code practise.
    nil
  end

  def public_collection_request?
    @public_collection_request ||= (api_admin_module? && request.path_parameters[:id].blank?)
  end

  def env
    request.env
  end

  def require_workspace_feature(feature_name)
    return true if Workspace.current.features_included?(feature_name)
    redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  def log_v2_requests_from_mkp?
    false
  end
end
