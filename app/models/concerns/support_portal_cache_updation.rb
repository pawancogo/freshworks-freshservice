# frozen_string_literal: true

module SupportPortalCacheUpdation
  extend ActiveSupport::Concern
  include Redis::PortalRedis

  included do
    after_commit :increment_version, unless: -> { ::Account.current&.new_signup? }
  end

  def increment_version
    Account.current&.incr_portal_cache_version
  end
end
