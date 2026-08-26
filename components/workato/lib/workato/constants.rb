# frozen_string_literal: true

module Workato
  module Constants
    EXTERNAL_ACCOUNT_PREFIX = 'E'

    TRIAL_PLAN_FREE_TASKS_COUNT = 500

    ADDON_BASE_COUNT = {
        recurring: 5000,
        non_recurring: 2500
    }

    EMPLOYEE_ONBOARDING_MODULE = 'onboarding'

    OFFBOARDING_MODULE = 'offboarding'

    APP_TYPE_FEATURES = {
        'ats' => [:employee_onboarding]
    }

    ORIGIN_ALLOWED_LIST = ['https://*.freshservice.com']

    ANCESTOR_ALLOWED_LIST = ['https://*.cloudfront.net', 'https://*.freshworks.com', 'https://*.freshservice.com', 'http://*.freshcloud.io']

    CUSTOMER_RECIPES_FOLDER = 'Editable Recipes'

    CALLBACK_SUCCESS_MSG = 'Workato API Received'

    TOKEN_PARAM = 'usage_and_error_alert'

    RECHARGE_THRESHOLD = 90

    LOOKUP_TABLES = {
      tenant_alert: 'Alert Preferences'
    }

    RECIPE_CONNECTION_PARAMS = {
        workato_app: { 'connecting_to_account': 'current', '_settings_version': '2' },
        rest: { 'ssl_params': 'false', '_settings_version': '2', 'auth_type': 'headers', 'header_pair': [{ 'param': 'TOKEN' }] }
    }

    ALERT_TYPES = {
        1 => 'error_alert',
        2 => 'usage_alert',
        3 => 'recipe_activation_alert'
    }

    RECIPES = {
        'error_alert': 'Error Alert',
        'recipe_paused_alert': 'Recipe Paused Alert'
    }

    WORKATO_REST_APIS = {
      create_tenant: {
          method: "post",
          webhook: true
      },
      fetch_tenant: {
          method: "get",
          rest_url: "api/managed_users/%{id}"
      },
      update_tenant: {
          method: "put",
          rest_url: "api/managed_users/%{id}"
      },
      list_tenants: {
          method: "get",
          rest_url: "api/managed_users?page=%{page}"
      },
      fetch_connections: {
          method: "get",
          rest_url: "api/managed_users/%{id}/connections?",
          filter_params: [:folder_id, :provider]
      },
      fetch_folders: {
          method: "get",
          rest_url: "api/managed_users/%{id}/folders?",
          filter_params: [:parent_id]
      },
      update_connection: {
          method: "put",
          rest_url: "api/managed_users/%{id}/connections/%{connection_id}"
      },
      fetch_recipes: {
          method: "get",
          rest_url: "api/managed_users/%{id}/recipes?",
          filter_params: [:folder_id]
      },
      start_recipe: {
          method: "put",
          rest_url: "api/managed_users/%{id}/recipes/%{recipe_id}/start"
      },
      stop_recipe: {
          method: "put",
          rest_url: "api/managed_users/%{id}/recipes/%{recipe_id}/stop"
      },
      create_recipe: {
        method: "post",
        rest_url: "api/managed_users/%{id}/recipes"
        },
      clone_recipe: {
        method: "post",
        rest_url: "api/managed_users/%{id}/recipes/%{recipe_id}/copy"
        },
      fetch_endpoints: {
          method: "get",
          rest_url: "api/managed_users/%{id}/api_endpoints"
      },
      setup_endpoints: {
          method: "post",
          webhook: true
      },
      fetch_access_profiles: {
          method: "get",
          rest_url: "api/managed_users/%{id}/api_access_profiles"
      },
      refresh_secret: {
          method: "put",
          rest_url: "api/managed_users/%{id}/api_access_profiles/%{profile_id}/refresh_secret"
      },
      delete_tenant: {
          method: "delete",
          rest_url: "api/managed_users/%{id}"
      },
      fetch_members: {
          method: "get",
          rest_url: "api/managed_users/%{id}/members"
      },
      fetch_task_usage: {
          method: "get",
          rest_url: "api/managed_users/usage"
      },
      fetch_lookup_tables: {
        method: "get",
        rest_url: "api/managed_users/%{id}/lookup_tables"
      },
      fetch_lookup_table_row: {
        method: "get",
        rest_url: "api/managed_users/%{id}/lookup_tables/%{lookup_id}/rows?by[App]=%{app}"
      },
      create_lookup_table_row: {
        method: "post",
        rest_url: "api/managed_users/%{id}/lookup_tables/%{lookup_id}/rows"
      },
      update_lookup_table_row: {
        method: "put",
        rest_url: "api/managed_users/%{id}/lookup_tables/%{lookup_id}/rows/%{row_id}"
      }
    }
  end
end
