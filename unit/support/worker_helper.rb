# frozen_string_literal: true

# Common stubs for worker unit tests
# Usage: require "#{ROOT}/unit/support/worker_helper"

# Mock base classes that aren't loaded in unit tests
class BaseWorker
  def self.sidekiq_options(options = {})
    @sidekiq_options = options
  end

  # Mock the set_current_user method that's commonly used in worker tests
  def set_current_user(args)
    # No-op for unit tests
  end
end
