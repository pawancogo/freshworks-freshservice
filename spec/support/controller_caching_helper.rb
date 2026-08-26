# frozen_string_literal: true

module ControllerCachingHelper
  def fetch_api_response_from_cache(path: , entity: , locale: I18n.locale)
    version_key = DataVersion::Account.version_for(account_id: @account.id, entity: entity)
    cache_token = DataVersion::Account.api_cache_key(entity: entity)

    key = MemcacheKeys.multi_key(cache_token, @account.id, "#{path}/#{locale}/#{version_key}")
    MemcacheKeys.get_from_cache(key)
  end
end
