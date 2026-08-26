# frozen_string_literal: true
require 'cloud_wrapper/cdn'

module CloudAdapter
  module Cdn
    extend self

    CF_FLAGS = {
      cdn_enabled_on_signup: 0,
      cdn_enabled: 1,
      cdn_disabled: 2
    }.freeze

    S3_BUCKET_DOMAIN_MAPPING = {
        S3_CONFIG[:bucket] => CLOUD_FRONT_CONFIG[:attachments_domain],
        S3_CONFIG[:itil_bucket] => CLOUD_FRONT_CONFIG[:itildesk_domain]
    }.freeze

    private_constant :S3_BUCKET_DOMAIN_MAPPING, :CF_FLAGS

    def cdn_enabled?(bucket_name)
      return false if !S3_BUCKET_DOMAIN_MAPPING.key?(bucket_name)
      cf_settings = MemoizeUntil.min(:cloud_front_settings) { BaseRedis.get_key(Redis::RedisKeys::CLOUD_FRONT_SETTINGS).to_i }
      return true if cf_settings == CF_FLAGS[:cdn_enabled]
      return false if cf_settings == CF_FLAGS[:cdn_disabled]
      Account.current&.attachments_from_cdn?
    end

    def cloud_front_domain(bucket_name)
      "https://#{Account.current.domain}#{S3_BUCKET_DOMAIN_MAPPING[bucket_name]}"
    end

    def enable!
      BaseRedis.set_key(Redis::RedisKeys::CLOUD_FRONT_SETTINGS, CF_FLAGS[:cdn_enabled])
    end

    def disable!
      BaseRedis.set_key(Redis::RedisKeys::CLOUD_FRONT_SETTINGS, CF_FLAGS[:cdn_disabled])
    end

    def enable_for_signups!
      BaseRedis.set_key(Redis::RedisKeys::CLOUD_FRONT_SETTINGS, CF_FLAGS[:cdn_enabled_on_signup])
    end

    def create_invalidation(distribution_id, invalidation_batch, options = {})
      CloudWrapper::Cdn.create_invalidation(get_cloud_provider, distribution_id, invalidation_batch, options)
    end

    def get_invalidation(distribution_id, invalidation_id, options = {})
      CloudWrapper::Cdn.get_invalidation(get_cloud_provider, distribution_id, invalidation_id, options)
    end

    private

    def get_cloud_provider
      CloudAdapter.get_cloud_provider(name.demodulize.downcase)
    end
  end
end
