# frozen_string_literal: true
class UserNudges
  def initialize
    @account = Account.current
    @user = User.current
  end

  def fetch
    cached_nudges.presence || cache_new_nudges
  end

  private

  def cache_new_nudges
    BaseRedis::set_key_and_expiry(cache_key, new_nudges.to_json, 1.day.to_i)
    new_nudges
  end

  def new_nudges
    @new_nudges ||= UserNudges::Generator.new.call
  end

  def cached_nudges
    JSON.parse(BaseRedis.get_key(cache_key) || '{}').with_indifferent_access
  end

  def cache_key
    Redis::RedisKeys::NUDGES % { account_id: @account.id, user_id: @user.id }
  end
end
