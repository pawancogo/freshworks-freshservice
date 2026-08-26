# frozen_string_literal: true

module AwsNativeAppDeprecation
  extend self

  # acceptance_details format is
  # { deprecate_flag: true, warning_enable_time: Time.now.utc, deprecation_time: Time.now.utc + 25.days }
  # agent_details - contains agent information who accepted the warning
  # { id: current_user.id, email: current_user.email, agent_accepted: true,
  # name: current_user.name, agent_agreement_time: Time.now.utc,
  # deprecate_flag: true, warning_enable_time: Time.now.utc, deprecation_time: Time.now.utc + 25.days
  # support_help_needed: params['support_help_needed'] }
  def set(account_id, acceptance_details)
    Rails.logger.debug { "AwsNative-Acceptance-data, account_id:#{account_id}, acceptance_details: #{acceptance_details}" }
    BaseRedis.save_full_hash_in_key(key(account_id), acceptance_details)
  end

  def get(account_id)
    BaseRedis.get_full_hash(key(account_id))
  end

  def exists?(account_id)
    BaseRedis.key_exists?(key(account_id))
  end

  def remove(account_id)
    BaseRedis.remove_key(key(account_id))
  end

  def key(account_id)
    Redis::RedisKeys.key(:deprecation_of_aws_native_app, account_id)
  end
end
