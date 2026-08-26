# frozen_string_literal: true

# We do not run memcache in test environment and hence memcache calls throw and
# exception in test environment. To avoid this we are using this module to mock
# the memcache calls in the test environment
module FakeDalli
  class << self
    def with
      yield self
    end

    # This method intentionally returns nil, to mimic a cache miss
    def get(key, raw = false)
      nil
    end

    # This method is intentionally left empty, to mimic a cache memcache set to nil
    def set(key, value, expiry = 0, raw = false)
    end

    # This method is intentionally left empty, to mimic a cache memcache delete
    def delete(key)
    end

    def get_cas(key)
      nil
    end

    def set_cas(key, value, cas_token, expiry)
    end

    def add(key, value, expiry)
    end
  end
end

# The FakeDalli class will be removed post migration of $memcache to Rails.cache in the codebase.
# This is a temporary solution to reduce the spec's overall execution time.
# More details can be found in the PR: https://github.com/freshdesk/itildesk/pull/24355
$memcache = FakeDalli
