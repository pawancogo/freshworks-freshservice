class WhitelistUser < ActiveRecord::Base
  not_sharded

  self.primary_key = :id

	include Cache::Memcache::WhitelistUser
    
    # It is used by NOC team to whitelist some of the blocked users. They will
    # provide both account id and user id
	

	validates_presence_of :user_id, :account_id

	validates_uniqueness_of :user_id, :scope => :account_id

	validates_numericality_of :user_id, :account_id

	after_commit :clear_whitelist_users_cache

end