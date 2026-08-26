# frozen_string_literal: true
module Marketplace::ApiActions
  include Va::OrchestrationConstants

  def load_orchestration_apps
    return {} unless Account.current.workflow_apps? || Account.current.workflow_orchestration?
    key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    cache_data = MemcacheKeys.get_from_cache(key)
    if cache_data.nil?
      cache_data = {}
      api_response = get_action_apps
      MemcacheKeys.cache(key, cache_data = api_response, MarketplaceConfig::CACHE_INVALIDATION_TIME) if api_response.present? && api_response != FAILED_ERR
    end
    cache_data
  end

  def get_devops_apps
    devops_apps_hash = {}
    app = fetch_devops_apps
    return nil if app.blank? || (app.respond_to?(:status) && failure_status?(app.status))
    app.body['apps'].each do |app|
      devops_apps_hash[app['name']] = app
    end
    devops_apps_hash
  end

  def get_esign_apps
    begin
      key = MemcacheKeys.key(:esign_apps, Account.current.id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil?
        api_response = get_esign_apps_details
        MemcacheKeys.cache(key, cache_data = api_response, MarketplaceConfig::CACHE_INVALIDATION_TIME) unless api_response.nil?
      end
      cache_data
    rescue StandardError => e
      Rails.logger.error("Error fetching eSign apps: #{e.message}")
      NewRelic::Agent.notice_error(e, {description: 'Error fetching eSign apps', account_id: Account.current.id})
      return FAILED_ERR
    end
  end

  def sanitized_esign_apps
    response = get_esign_apps
    return response unless response.is_a?(Array)
    response.map { |item| item.reject { |key, _| key.eql?(:configs) || key.eql?(:version_id) } }
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  # rubocop:disable Metrics/AbcSize
  private

  def get_action_apps
    installed_apps = fetch_installed_apps
    orch_app = fetch_orch_apps
    Rails.logger.info("Installed apps: #{installed_apps.inspect} and orchestrator apps: #{orch_app.inspect}")
    orch_app_ids = (orch_app && orch_app.status.between?(200, 300) && orch_app.body['apps'].present?) ? orch_app.body['apps'].map { |app| app['id'] } : []
    installed_app_ids = (installed_apps && installed_apps.status.between?(200, 300) && installed_apps.body['installations'].present?) ? installed_apps.body['installations'].map { |app| app['app_id'] } : []
    return FAILED_ERR if !installed_apps || failure_status?(installed_apps.status) || installed_apps.body.nil? || installed_apps.body['installations'].nil?
    wf_orc_apps = {installed_apps:{}, non_installed_apps: {}}
    Rails.logger.info("Processing apps config")
    orch_app.body['apps'].each do |orch_apps|
      wf_orc_apps[:non_installed_apps][orch_apps['name']] = orch_apps if installed_app_ids.exclude?(orch_apps['id'])
    end
    installed_apps.body['installations'].each do |installed_mkp_app|
      next if (installed_mkp_app['version_id'].nil? || installed_mkp_app['app_id'].nil?) || (orch_app_ids.present? && orch_app_ids.exclude?(installed_mkp_app['app_id']))
      resp_action = fetch_action_apps(installed_mkp_app['app_id'])
      resp_version = fetch_app_version(installed_mkp_app['app_id'], installed_mkp_app['version_id'])
      next if (resp_version.body['actions'].blank? || failure_status?(resp_version.status)) || failure_status?(resp_action.status)
      app_details = {}
      app_details['configs'] = []
      app_details['credentials'] = []
      if installed_mkp_app['settings'].present?
        if installed_mkp_app['settings']['storeData'].present?
          installed_mkp_app['settings']['storeData'].each do |data|
            app_details['configs'].push({ name: data['account_name'], value: data['account_name'], config_id: data['config_id'], config_data: data })
            app_details['credentials'].push({ name: data['account_name'], value: data['credentials']})  if data['credentials'].present?
          end
        end
        app_details['is_on_premise'] = installed_mkp_app.dig('settings', 'is_on_premise') || false
        app_details['non_metered'] = installed_mkp_app.dig('settings', 'non_metered') || false
      end
      app_details['name'] = resp_action.body['name']
      app_details['display_name'] = resp_action.body.dig('locale', 'texts', 'display_name')
      app_details.merge!(installed_mkp_app.slice('app_id', 'id', 'version_id', 'enabled'))
      action_details = {}
      resp_version.body['actions'].each do |ext_action|
        action = {'name' => ext_action['display_name'], 'description' => ext_action['description'], 'response' => ext_action['response'] }
        action.merge!({'properties' => ext_action['parameters']['properties'], 'required' => ext_action['parameters']['required'] }) if ext_action.dig('parameters', 'properties')
        action_details[ext_action['name']] = action
      end
      app_details['actions'] = action_details
      wf_orc_apps[:installed_apps][app_details['name']] = app_details
    end
    wf_orc_apps
  end

  def get_esign_apps_details
    installed_apps = fetch_installed_apps
    esign_apps = fetch_esign_apps
    Rails.logger.info("Installed apps: #{installed_apps.inspect} and esign apps: #{esign_apps.inspect}")
    raise RuntimeError, "Failed to fetch details from marketplace" if !installed_apps || failure_status?(installed_apps.status) || installed_apps.body.nil? || installed_apps.body['installations'].nil? || !esign_apps || failure_status?(esign_apps.status) || esign_apps.body.nil? || esign_apps.body['apps'].nil?
    Rails.logger.info("Processing apps config")
    esign_app_details = build_esign_app_details(esign_apps)
    update_installed_esign_apps(installed_apps.body['installations'], esign_app_details)
    esign_app_details.values
  end

  def build_esign_app_details(esign_apps)
    esign_app_details = {}
    app_id_name_mapping = MarketplaceConfig::MKP_EXTENSION_IDS.invert
    (esign_apps.body['apps'] || []).each do |esign_app|
      app_details = {
        id: esign_app['id'].to_i,
        name: esign_app.dig('locale', 'texts', 'display_name') || esign_app['name'],
        esign_provider_name: app_id_name_mapping[esign_app['id'].to_i],
        description: esign_app.dig('locale', 'texts', 'overview'),
        icon_url: esign_app.dig("cover_arts", 0, "resolutions")&.values&.find { |res| res.is_a?(Hash) && res["url"].present? }&.dig("url")
      }
      esign_app_details[esign_app['id'].to_i] = app_details
    end
    esign_app_details
  end

  def update_installed_esign_apps(installed_apps, esign_app_details)
    esign_apps_ids = esign_app_details.keys
    installed_apps.each do |installed_mkp_app|
      next if (installed_mkp_app['version_id'].nil? || installed_mkp_app['app_id'].nil?) || (esign_apps_ids.present? && esign_apps_ids.exclude?(installed_mkp_app['app_id'].to_i))
      app_details = esign_app_details[installed_mkp_app['app_id'].to_i]
      next if app_details.nil?
      installation_details = {
        installed_app_id: installed_mkp_app['id'].to_i,
        esign_enabled: installed_mkp_app.dig('settings', 'eSignEnabled'),
        app_enabled: installed_mkp_app['enabled'],
        version_id: installed_mkp_app['version_id'],
        show_upgrade: !installed_mkp_app['settings']&.key?('eSignEnabled')
      }
      app_details.merge!(installation_details)
      next if installed_mkp_app.dig('settings', 'eSignConfig').nil?
      app_details[:configs] = installed_mkp_app.dig('settings', 'eSignConfig').slice("integration_key", "rsa_private_key", "is_production", "api_username", "api_account_id", "fs_domain", "config_id", "fs_api_key", "test_mode")
    end
  end

  def get_storage_apps
    begin
      key = MemcacheKeys.key(:storage_apps, Account.current.id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil?
        api_response = get_storage_apps_details
        MemcacheKeys.cache(key, cache_data = api_response, MarketplaceConfig::CACHE_INVALIDATION_TIME) unless api_response.nil?
      end
      cache_data
    rescue StandardError => e
      Rails.logger.error("Error fetching storage apps: #{e.message}")
      NewRelic::Agent.notice_error(e, {description: 'Error fetching storage apps', account_id: Account.current.id})
      return FAILED_ERR
    end
  end

  def get_storage_apps_details
    installed_apps = fetch_installed_apps
    storage_apps = fetch_storage_apps
    Rails.logger.info("Installed apps: #{installed_apps.inspect} and storage apps: #{storage_apps.inspect}")
    raise RuntimeError, "Failed to fetch details from marketplace" if !installed_apps || failure_status?(installed_apps.status) || installed_apps.body.nil? || installed_apps.body['installations'].nil? || !storage_apps || failure_status?(storage_apps.status) || storage_apps.body.nil? || storage_apps.body['apps'].nil?
    Rails.logger.info("Processing storage apps config")
    storage_app_details = build_storage_app_details(storage_apps)
    update_installed_storage_apps(installed_apps.body['installations'], storage_app_details)
    storage_app_details.values
  end

  def build_storage_app_details(storage_apps)
    storage_app_details = {}
    app_id_name_mapping = MarketplaceConfig::MKP_EXTENSION_IDS.invert
    (storage_apps.body['apps'] || []).each do |storage_app|
      app_details = {
        id: storage_app['id'].to_i,
        name: storage_app.dig('locale', 'texts', 'display_name') || storage_app['name'],
        storage_provider_name: app_id_name_mapping[storage_app['id'].to_i],
        description: storage_app.dig('locale', 'texts', 'overview'),
        icon_url: storage_app.dig("cover_arts", 0, "resolutions")&.values&.find { |res| res.is_a?(Hash) && res["url"].present? }&.dig("url")
      }
      storage_app_details[storage_app['id'].to_i] = app_details
    end
    storage_app_details
  end

  def update_installed_storage_apps(installed_apps, storage_app_details)
    storage_apps_ids = storage_app_details.keys
    installed_apps.each do |installed_mkp_app|
      next if (installed_mkp_app['version_id'].nil? || installed_mkp_app['app_id'].nil?) || (storage_apps_ids.present? && storage_apps_ids.exclude?(installed_mkp_app['app_id'].to_i))
      app_details = storage_app_details[installed_mkp_app['app_id'].to_i]
      next if app_details.nil?
      installation_details = {
        installed_app_id: installed_mkp_app['id'].to_i,
        app_enabled: installed_mkp_app['enabled'],
        version_id: installed_mkp_app['version_id'],
        site_url: installed_mkp_app.dig('settings', 'rootSiteUrl')
      }
      app_details.merge!(installation_details)
    end
  end

  # rubocop:enable Metrics/AbcSize
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  # 1st retry will be done after 2 seconds
  # 2nd retry will be done after 4 seconds
  def fetch_from_marketplace(url, payload, global = false, v1_api = false)
    retry_count = 0
    begin
      client = request_client(url, payload, global, v1_api)
      return client.get
    rescue Exception => e
      retry_count += 1
      Rails.logger.error("Marketplace GET API failed - account: #{Account.current.id} error_message: #{e.inspect} retry_count: #{retry_count}")
      NewRelic::Agent.notice_error(e, { description: 'Marketplace GET API failed', account_id: Account.current.id, retry_count: retry_count })
      return false unless retry_count < 3
      sleep 2**retry_count
      retry
    end
  end

  def fetch_installed_apps
    payload = INSTALLED_APP_PARAMS
    url = MKP_API_INSTALLATIONS
    response = fetch_from_marketplace(url, payload)
    Rails.logger.error("fetch_installed_apps account: #{Account.current.id} status: #{response.status} error_response: #{response.inspect}") if response && failure_status?(response.status)
    response
  end

  def fetch_action_apps(app_id)
    url = "#{MKP_API_V2}/apps/#{app_id}"
    response = fetch_from_marketplace(url, {}, true)
    Rails.logger.error("fetch_action_apps account: #{Account.current.id} status: #{response.status} error_response: #{response.inspect}") if response && failure_status?(response.status)
    response
  end

  def fetch_app_version(app_id, version_id)
    url = "#{MKP_API_V2}/apps/#{app_id}/versions/#{version_id}"
    response = fetch_from_marketplace(url, {}, true)
    Rails.logger.error("fetch_app_version account: #{Account.current.id} status: #{response.status} error_response: #{response.inspect}") if response && failure_status?(response.status)
    response
  end

  def fetch_orch_apps
    url = "#{MarketplaceConfig::MKP_API_V1_URL}/collections/#{MarketplaceConfig::ORCHESTRATION_COLLECTION_NAME}?account=#{Account.current.id}&include=installed"
    response = fetch_from_marketplace(url, {}, false, true)
    if response.respond_to?(:body) && response.body.is_a?(Hash) && response.body['apps'].is_a?(Array)
      response.body['apps'].each do |app|
        app['id'] = app['id'].to_s if app.key?('id')
      end
    end
    Rails.logger.error("fetch_orch_apps account: #{Account.current.id} status: #{response.status} error_response: #{response.inspect}") if response && failure_status?(response.status)
    response
  end

  def fetch_devops_apps
    begin
      query_string = DEVOPS_CATEGORY_PARAMS.to_query
      client = request_client("#{MKP_API_V2}/apps?#{query_string}", {}, true)
      client.get
    rescue Exception => e
      Rails.logger.error("Marketplace API GET DEVOPS APPS failure - account: #{Account.current.id} error_message: #{e.inspect}")
      NewRelic::Agent.notice_error(e, {description: 'Marketplace API GET DEVOPS APPS failure', account_id: Account.current.id})
      return {}
    end
  end

  def fetch_esign_apps
    query_string = {account: Account.current.id, include: "installed"}.to_query
    client = request_client("#{MarketplaceConfig::MKP_API_V1_URL}/collections/e_signature_apps?#{query_string}", {}, false, true)
    client.get
  end

  def fetch_storage_apps
    query_string = {account: Account.current.id, include: "installed"}.to_query
    client = request_client("#{MarketplaceConfig::MKP_API_V1_URL}/collections/document_storage?#{query_string}", {}, false, true)
    client.get
  end

  def request_client(url, payload = {}, global = false, v1_api = false)
    FreshRequest::Client.new(
      api_endpoint: url,
      payload: payload,
      circuit_breaker: WF_ACTION_CB,
      headers: v1_api ? mkp_req_header_v1 : mkp_req_header(global),
      conn_timeout: WF_ACTION_TIMEOUT,
      read_timeout: WF_ACTION_TIMEOUT
    )
  end

  def failure_status?(status)
    status.between?(400, 599)
  end

  def mkp_req_header(global_api)
    token = global_api ? MKP_GLOBAL_KEY : MKP_POD_SPECIFIC_KEY
    account = Account.current
    request_id = SecureRandom.uuid
    payload = { account_id: account.id.to_s, product: MKP_WORKFLOW_TENANT, iss: MKP_WORKFLOW_ISS, iat: Time.now.utc.to_i,
                exp: (Time.now.utc + 30.minutes).to_i, account_domain: account.full_domain.to_s, sku: account.marketplace_sku }
    encoded_payload = JWT.encode payload, token
    Rails.logger.info("Marketplace API Actions RequestID::#{request_id}, AccountID::#{account.id}")
    { 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{encoded_payload}", 'X-Request-ID' => request_id }
  end

  def mkp_req_header_v1
    account = Account.current
    payload = {
      account_id: account.id.to_s,
      domain: account.full_domain,
      time: Time.zone.now.to_f,
      sku: account.marketplace_sku
    }
    payload[:organisation_id] = account.organisation&.org_uid if account.freshid_org_v2_enabled?
    encoded_token = JWT.encode payload, MarketplaceConfig::MKP_API_SECRET, 'HS256'
    {
      'Content-Type' => 'application/json',
      'mkp-apikey' => MarketplaceConfig::DATA_PIPE_KEY,
      'mkp-auth-token' => encoded_token,
      'X-Request-ID' => SecureRandom.uuid
    }
  end

  def fetch_cloud_management_apps(app_id)
    begin
      query_string = { type: 'marketplace', product: 'freshservice', app_id: app_id }.to_query
      client = request_client("#{MKP_API_INSTALLATIONS}?#{query_string}", {})
      client.get
    rescue Exception => e
      Rails.logger.debug("message=failed to fetch marketplace apps, app_id=#{app_id} account_id=#{Account.current.id}, error_message=#{e.message}, error_backtrace=#{e.backtrace}")
      NewRelic::Agent.notice_error(e, {description: "Exception while fetching marketplace app with ID #{app_id}", account_id: Account.current.id})
      return false
    end
  end

  def load_cloud_management_app(app_id)
    key = MemcacheKeys.key(:cloud_management_apps_v1, Account.current.id)
    cache_data = MemcacheKeys.get_from_cache(key) || store_cloud_apps_in_cache(key, app_id)
    app_data_present = cache_data.key?(app_id.to_s)
    store_cloud_apps_in_cache(key, app_id, cache_data) unless app_data_present
    cache_data
  end

  def store_cloud_apps_in_cache(key, app_id, cache_data = {})
    api_response = fetch_cloud_management_apps(app_id)
    cache_data[app_id] = api_response
    MemcacheKeys.cache(key, cache_data, MarketplaceConfig::CACHE_INVALIDATION_TIME)
    cache_data
  end
end
