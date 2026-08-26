class Organisation < ActiveRecord::Base
  not_sharded

  after_commit :clear_cache_by_organisation_id, :clear_cache_by_account_id, :clear_org_cache_from_redis
  after_commit :enqueue_citadel_updates_for_domain_change, on: :update, if: :saved_change_to_domain?

  has_many :org_accounts, class_name: 'OrgAccount', foreign_key: :org_id, dependent: :destroy, inverse_of: :org
  xss_sanitize only: :name, plain_sanitizer: :name
  alias_attribute :organisation_id, :org_uid

  def clear_cache_by_organisation_id
    key = MemcacheKeys.key(:organisation_by_organisation_id, self.org_uid)
    MemcacheKeys.delete_from_cache key
  end

  def clear_org_cache_from_redis
    key = Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % {organisation_domain: domain}
    $redis_others.del(key)
    RequestStore.delete(key)
  end

  def account_ids
    ## OVERRIDDEN ##
    self.org_accounts.pluck(:account_id)
  end

  def clear_cache_by_account_id
    account_ids.each do |account_id|
      if Account.current.present?
        Account.current.clear_organisation_from_cache(account_id)
      else
        key = MemcacheKeys.key(:organisation_by_account_id, account_id)
        MemcacheKeys.delete_from_cache key
      end
    end
  end

  def enqueue_citadel_updates_for_domain_change
    return if domain.blank?

    account_ids.each do |account_id|
      SidekiqWorker.enqueue(
        UpdateCitadel,
        {
          account_id: account_id,
          action: :update_account,
          metadata: { 'fw-otel-organisation-domain' => domain }
        }
      )
    end
  end

  # class methods
  class << self
    def current
      Account.current&.organisation_from_cache
    end

    def fetch_by_account_id(account_id)
      ## OVERRIDDEN ##
      return if account_id.blank?
      key = MemcacheKeys.key(:organisation_by_account_id, account_id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = Organisation.find_by(id: OrgAccount.find_by(account_id: account_id).try(:org_id))
        MemcacheKeys.cache(key, cache_data, 2.months.to_i) if cache_data
      end
      cache_data
    end

    def fetch_by_organisation_id(organisation_id)
      ## OVERRIDDEN ##
      return if organisation_id.blank?
      key = MemcacheKeys.key(:organisation_by_organisation_id, organisation_id)
      MemcacheKeys.fetch(key) { Organisation.find_by(org_uid: organisation_id) }
    end
  end
end
