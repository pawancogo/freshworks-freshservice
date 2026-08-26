# frozen_string_literal: true

module Ams
  class UpdateAccountService
    include Constants
    def perform(attributes)
      if current_account
        update_account(attributes)
      else
        # Handling separately when an account is blocked
        Sharding.admin_select_shard_of(attributes[:account_id]) do
          Account.fetch_by_id(attributes[:account_id]).make_current
          update_account(attributes)
        end
      end
    end

    private

    def current_account
      @account ||= Account.current
    end

    def system_user
      @user ||= current_account.system_user_from_cache
    end

    def update_account(attributes)
      @response = ProxyService.new({ account: payload(attributes) }, update_url, :PUT).perform
    end

    def payload(attributes)
      attributes.reverse_merge(
        PAYLOAD_KEY[:name] => current_account.name,
        PAYLOAD_KEY[:system_user_id] => system_user.id,
        PAYLOAD_KEY[:full_domain] => current_account.full_domain,
        PAYLOAD_KEY[:freshid_org_uid] => current_account.organisation&.org_uid,
      ).select { |key, _value| ACCOUNT_FIELDS.include?(key) }
    end

    def update_url
      "#{CHANNEL_ENDPOINTS[:ams_account]}/#{config[:ams_account_id]}"
    end

    def config
      @config ||= Ams.account_config.config
    end
  end
end
