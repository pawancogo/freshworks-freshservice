module YirHelper
	def year_in_review_enabled?
    can_view_year_in_review? && !current_account.analytics_disabled? && (defined?(@year_in_review_enabled) ? @year_in_review_enabled : 
    @year_in_review_enabled = BaseRedis.key_exists?(Redis::RedisKeys.key(:year_in_review, current_account.id)))
  end

  def year_in_review_hash
    BaseRedis.get_full_hash(Redis::RedisKeys.key(:year_in_review, current_account.id))
  end

  def can_view_year_in_review?
    current_user.can_view_all_tickets?
  end
end