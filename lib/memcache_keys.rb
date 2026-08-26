module MemcacheKeys
  STAGING_EXPIRY = 3.days.to_i
  KEY_HASH = YAML.load_file(File.join(Rails.root, 'config', 'memcached_keys.yml')).symbolize_keys!

  AVAILABLE_QUEST_LIST = "AVAILABLE_QUEST_LIST:%{user_id}:%{account_id}"

  DEPARTMENT_FORM = "v1/DEPARTMENT_FORM:%{account_id}"

  SOLUTION_CATEGORIES = "v1/SOLUTION_CATEGORIES:%{portal_id}"

  AUTO_REFRESH_AGENT_DETAILS = "AGENT_DETAILS:%{account_id}:%{user_id}"

  DEFAULT_BUSINESS_CALENDAR = "v1/DEFAULT_BUSINESS_CALENDAR:%{account_id}"

  GLOBAL_BLACKLISTED_IPS = "v1/GLOBAL_BLACKLISTED_IPS"

  WHITELISTED_USERS = "v1/WHITELISTED_USERS"

  POD_SHARD_ACCOUNT_MAPPING = "v1/POD_SHARD_ACCOUNT_MAPPING:%{pod_info}:%{shard_name}"

  ALL_SUBSCRIPTION_PLANS = "ALL_SUBSCRIPTION_PLANS"

  MARKETPLACE_DEVOPS_CATEGORY = "MARKETPLACE_DEVOPS_CATEGORY"

  # Marketplace keys

  # INSTALLED_FRESHPLUGS = "v1/FA:%{page}:PLUGS:%{account_id}"

  # FRESHPLUG_CODE = "v1/FA:PLUG:%{version_id}"

  EXTENSION_CATEGORIES = "v1/FA:EXTENSION_CATEGORIES"

  MKP_EXTENSIONS = "v1/FA:MKP_EXTENSIONS:%{category_id}:%{type}:%{locale_id}:%{sort_by}"

  # CUSTOM_APPS = "v1/FA:CUSTOM_APPS:%{account_id}:%{locale_id}"

  # EXTENSION_DETAILS = "v1/FA:EXTENSION:%{extension_id}:%{locale_id}"

  # VERSION_DETAILS = "v1/FA:VERSION:%{version_id}"

  # CONFIGURATION_DETAILS = "v1/FA:CONFIGURATIONS:%{version_id}:%{locale_id}"

  # IFRAME_SETTINGS = "v1/FA:IFRAME_SETTINGS:%{version_id}"

  # Itil Custom Fields related keys

  CMDB_RELATIONSHIP_TYPES = "v1/RELATIONSHIP_TYPES:%{account_id}"

  CONTRACT_TYPE_FIELDS = "v1/CONTRACT_TYPE_FIELDS:%{account_id}:%{contract_type_id}"

  CONTRACT_TYPES = "v2/CONTRACT_TYPES:%{account_id}"

  INCLUDED_CI_TYPES = "v1/INCLUDED_CI_TYPES:%{account_id}"

  EXCLUDED_CI_TYPES = "v1/EXCLUDED_CI_TYPES:%{account_id}"

  # Itil filters related keys
  CMDB_DISCOVERY_FIELDS = "v2/CMDB_DISCOVERY_FIELDS:%{account_id}"

  SERVICE_AUTHENTICATION = "v2/INTEGRATED_SERVICE:%{account_id}:%{service_authentication_id}"

  USER_ASSET_FILTERS = "v1/ASSET_VIEWS:%{user_id}:%{account_id}"
  # END Itil

  SOFTWARE_SAAS_USER_COUNT = "v1/SAAS_USER_COUNT:%{account_id}:%{user_id}"

  ORG_PASSWORD_POLICY_ENABLED = "v1/ORG_PASSWORD_POLICY_ENABLED:%{org_uid}"

  WORKSPACE_FORM = "v1/WORKSPACE_FORM:%{account_id}"

  ENTITY_FORM = "v1/ENTITY_FORM:%{account_id}".freeze

  SKILL_ID = "v1/SKILL_ID:%{account_id}:%{intent}:%{entities}"

  class << self
    def key(key_type, value)
      raise StandardError.new("UnimplementedCacheKey") unless KEY_HASH.key?(key_type)
      "#{KEY_HASH[key_type]}:#{value}"
    end

    def multi_key(key_type, value1, value2)
      raise StandardError.new("UnimplementedCacheKey") unless KEY_HASH.key?(key_type)
      "#{KEY_HASH[key_type]}:#{value1}:#{value2}"
    end

    def agent_type(user) # pass user as argument
      user.can_view_all_tickets? ? "UNRESTRICTED" : "RESTRICTED"
    end

    def memcache_local_key(key, account = Account.current, user = User.current)
      key % {account_id: account.id, agent_type: agent_type(user) , user_id: user.id}
    end

    def memcache_view_key(key, account = Account.current, user = User.current)
      "views/#{memcache_local_key(key, account, user)}"
    end

    def memcache_delete(key, account = Account.current, user = User.current)
      newrelic_begin_rescue do
        key = memcache_view_key(key, account, user)
        $memcache.with do |client|
          client.delete(key)
        end
      end
    end

    def get_from_cache(key, raw = false)
      newrelic_begin_rescue { 
        $memcache.with do |client|
          client.get(key, raw) 
        end
      }
    end

    def get_multi_from_cache(keys)
      return {} if keys.blank?

      newrelic_begin_rescue do
         $memcache.with do |client|
          client.get_multi(*keys)
         end
      end || {}
    end

    def cache(key, value, expiry = 0, raw = false)
      expiry = override_expiry(expiry)
      newrelic_begin_rescue { 
        $memcache.with do |client|
          client.set(key, value, expiry, raw) 
         end
      }
    end

    def delete_from_cache(key)
      newrelic_begin_rescue do
        $memcache.with do |client|
          client.delete(key)
        end
      end
    end

    def set_null(value, expiry = 2.months.to_i)
      if value.nil?
        [NullObject.instance, 1.hour.to_i]
      else
        [value, expiry]
      end
    end

    def unset_null(value)
      value.is_a?(NullObject) ? nil : value
    end

    def get_with_cas(key)
      newrelic_begin_rescue do
         $memcache.with do |client|
          client.get_cas(key)
         end
      end
    end

    def set_with_cas(key, value, cas_token, expiry = 0)
      expiry = override_expiry(expiry)
      newrelic_begin_rescue do
        $memcache.with do |client|
          client.set_cas(key, value, cas_token, expiry)
         end
      end
    end

    def add(key, value, expiry = 0)
      newrelic_begin_rescue do
        $memcache.with do |client|
          client.add(key, value, expiry)
         end
      end
    end

    def clear_with_cas(key)
      set_with_cas(key, nil, 0, 2.months.to_i)
    end

    def fetch_cas(key, expiry = 2.months.to_i)
      key = ActiveSupport::Cache.expand_cache_key(key) if key.is_a?(Array)
      cache_data, cas_token = get_with_cas(key)
      if cache_data.nil? && block_given?
        value = yield
        payload, modified_expiry = set_null(value, expiry)
        add_or_set(key, payload, cas_token, modified_expiry)
      else
        value = unset_null(cache_data)
      end
      value
    end

    def fetch(key, expiry = 2.months.to_i, &block)
      key = ActiveSupport::Cache.expand_cache_key(key) if key.is_a?(Array)
      cache_data = get_from_cache(key)
      if cache_data.nil?
        value = block.call
        payload, modified_expiry = set_null(value, expiry)
        cache(key, payload, modified_expiry)
      else
        value = unset_null(cache_data)
      end
      value
    end

    def add_or_set(key, value, cas_token = 0, expiry = 0)
      if cas_token == 0
        add(key, value, expiry)
      else
        set_with_cas(key, value, cas_token, expiry)
      end
    end

    def delete_multiple_from_cache(keys)
      keys.each { |key| delete_from_cache(key) }
    end

    def override_expiry(expiry)
      expiry = STAGING_EXPIRY if (EnvHelper.staging? && !EnvHelper.load_test?) && expiry > STAGING_EXPIRY
      expiry
    end
  end
end
