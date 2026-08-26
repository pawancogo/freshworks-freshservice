class ServiceAuthentication < ApplicationRecord
	self.table_name = 'service_authentications'
	belongs_to_account
	belongs_to :service, :polymorphic => true
	after_commit :clear_discovery_secrets, on: [:update, :destroy], if: -> { Cmdb::Discovery::Constants::DISCOVERY_TOOLS.include?(service_type) }
	after_destroy :clear_cached_secrets

	private
		def clear_cached_secrets
			MemcacheKeys.delete_from_cache(MemcacheKeys::SERVICE_AUTHENTICATION % {:account_id => self.account_id, :service_authentication_id => self.id})
		end

		def clear_discovery_secrets
			MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:discovery_registration, Account.current.id, service_type))
		end
end