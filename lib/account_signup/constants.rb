# frozen_string_literal: true
module AccountSignup
  module Constants
    POD_NOT_SUPPORTED_FEATURES = {
      'podapsouth1': [:collaboration]
    }
    TRIAL_NOT_SUPPORTED_FEATURES = [:display_alert_intelligence].freeze
    FEATURES_TABLE_COLUMNS = %w(type account_id).freeze
    FLAGS_BY_REDIS_KEY = {
      'basic_auth_api_v2_deprecation' => Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH,
      'block_agent_deprecated_attrs' => Redis::RedisKeys::DEPRECATED_AGENT_ATTRIBUTE_BLOCKED,
      'deprecate_api_v1' => Redis::RedisKeys::DEPRECATE_API_V1_FOR_ALL,
      'freshid_post_logout_redirect' => Redis::RedisKeys::FRESHID_POST_LOGOUT_REDIRECT,
      'co_lookup_field_type' => Redis::RedisKeys::BO_FIELD_MIGRATION,
      'bo_analytics_enabled' => Redis::RedisKeys::BO_ANALYTICS_FLAG,
      'grow_calendly_req_demo' => Redis::RedisKeys::ENABLE_CALENDLY_REQUEST_DEMO,
      'itsm_aurora_search' => Redis::RedisKeys::NEW_SIGNUP_AURORA_SEARCH,
      'esm_template_form_seeding' => Redis::RedisKeys::ESM_DOC_LIST_VIEW_NEW_SIGNUPS,
      'esm_doc_list_view_m1' => Redis::RedisKeys::ESM_DOC_LIST_VIEW_NEW_SIGNUPS,
      'er_server_side_session_mgmt' => Redis::RedisKeys::ER_SSM_MGMT_FOR_NEW_SIGNUPS,
      'er_rbac_read_shadow_mode' => Redis::RedisKeys::RBAC_READ_SHADOW_MODE_FOR_NEW_SIGNUP,
      'er_rbac_fid_read_api' => Redis::RedisKeys::RBAC_FID_READ_API_FOR_NEW_SIGNUP
    }

    REDIS_KEYS = [
      Redis::RedisKeys::DEPRECATED_V2_API_BASIC_AUTH,
      Redis::RedisKeys::DEPRECATED_AGENT_ATTRIBUTE_BLOCKED,
      Redis::RedisKeys::DEPRECATE_API_V1_FOR_ALL,
      Redis::RedisKeys::FRESHID_POST_LOGOUT_REDIRECT,
      Redis::RedisKeys::DISABLE_USER_PASS_API_AUTH,
      Redis::RedisKeys::MSP_FRESHID_V2_SIGNUP_ENABLED,
      Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED,
      Redis::RedisKeys::BO_FIELD_MIGRATION,
      Redis::RedisKeys::BO_ANALYTICS_FLAG,
      Redis::RedisKeys::ENABLE_CALENDLY_REQUEST_DEMO,
      Redis::RedisKeys::NEW_SIGNUP_AURORA_SEARCH,
      Redis::RedisKeys::ER_SSM_MGMT_FOR_NEW_SIGNUPS,
      Redis::RedisKeys::ESM_DOC_LIST_VIEW_NEW_SIGNUPS,
      Redis::RedisKeys::NEW_SIGNUP_SERVICE_CATALOG_SEED_V2,
      Redis::RedisKeys::RBAC_READ_SHADOW_MODE_FOR_NEW_SIGNUP,
      Redis::RedisKeys::RBAC_FID_READ_API_FOR_NEW_SIGNUP
    ]
    SIGNUP_ADDONS = ['Freddy Copilot']
  end
end
