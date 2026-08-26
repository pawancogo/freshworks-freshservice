module MarketplaceConfig

  config = YAML.load_file(File.join(Rails.root, 'config', 'marketplace.yml'))[Rails.env].symbolize_keys

  API_URL = config[:api_url]
  ACC_API_URL = config[:acc_api_url]
  DEV_URL = config[:dev_portal_url]
  ADMIN_URL = config[:admin_url]
  MKP_OAUTH_URL = config[:mkp_oauth_url]
  MKP_API_URL = config[:mkp_api_url]
  MKP_API_SECRET = config[:mkp_api_secret]
  DATA_PIPE_URL = config[:data_pipe_url]
  DATA_PIPE_KEY = config[:data_pipe_key]
  API_AUTH_KEY = config[:api_auth_key]
  DEV_OAUTH_KEY = config[:dev_oauth_key]
  DEV_OAUTH_SECRET = config[:dev_oauth_secret]
  ADMIN_OAUTH_KEY = config[:admin_oauth_key]
  ADMIN_OAUTH_SECRET = config[:admin_oauth_secret]
  CDN_STATIC_ASSETS = config[:cdn_static_assets]
  CACHE_INVALIDATION_TIME = config[:cache_invalidation_time]
  CUSTOM_APPS_CACHE_INVD_TIME = config[:custom_apps_cache_invd_time]
  INTEGRATIONS_CACHE_INVD_TIME = config[:integrations_cache_invd_time]
  ACC_API_TIMEOUT = { :read => config[:acc_api_read_timeout], :conn => config[:acc_api_conn_timeout] }
  MKP_OAUTH_TIMEOUT = { :read => config[:mkp_oauth_read_timeout], :conn => config[:mkp_oauth_conn_timeout] }
  GLOBAL_API_TIMEOUT = { :read => config[:global_api_read_timeout], :conn => config[:global_api_conn_timeout] }
  DATA_PIPE_TIMEOUT = { :read => config[:data_pipe_timeout], :conn => config[:data_pipe_timeout] }
  ACCOUNT_API_POLL_INTERVAL = config[:account_api_poll_interval]
  ACCOUNT_API_POLL_RETRY_LIMIT = config[:account_api_poll_retry_limit]
  TENANT_ID = config[:tenant_id]
  TENANT_NAME = config[:mkp_product_name]
  MKP_GALLERY_ENC_KEY = config[:mkp_gallery_enc_key]
  MKP_GALLERY_ENC_VECTOR = config[:mkp_gallery_enc_vector]
  ORCHESTRATION_COLLECTION_NAME = config[:orchestration_collection_name]
  SAAS_COLLECTION_NAME = config[:saas_collection_name]
  SAAS_IDM_APPS_COLLECTION_NAME = config[:saas_idm_apps_collection_name]
  SAAS_DIRECT_INTEGRATION_APPS_COLLECTION_NAME = config[:saas_direct_integration_apps_collection_name]
  FRESHPARENT_URL = config[:freshparent_url]
  MKP_REGION = config[:region]
  MKP_CB = FreshRequest::RedisUrlCb.new(
                max_failures: 5,
                trip_off_interval: 20,
                auto_on_after: 20,
                redis_client: $redis_integrations,
                namespace: "MKP_API"
              )
  DPROUTER_CB = FreshRequest::RedisUrlCb.new(
              max_failures: 5,
              trip_off_interval: 20,
              auto_on_after: 20,
              redis_client: $redis_integrations,
              namespace: "DP_ROUTER"
            )

  MKP_SAAS_IDM_APPS = config[:mkp_saas_idm_apps]

  MKP_SAAS_DIRECT_INTEGRATION_APPS = config[:mkp_saas_direct_integration_apps]

  MKP_EXTENSION_IDS = config[:mkp_extension_ids]

  MKP_VIEWER_URL = config[:mkp_viewer_url]
  SAAS_NATIVE_APPS = config[:saas_native_apps]
  CLIENT_ID_FRESHID_V2 = config[:client_id_freshid_v2]
  MKP_API_V1_URL = config[:mkp_api_v1_url]

end
