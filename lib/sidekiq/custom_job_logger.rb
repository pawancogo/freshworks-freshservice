# frozen_string_literal: true
require 'sidekiq/job_logger'

# This custom job logger is to override the default sidekiq jobs logger to avoid logging extra info for each job
module Sidekiq
  class CustomJobLogger < Sidekiq::JobLogger
    def call(item, queue)
      begin
        yield
      rescue Exception
        raise
      end
    end
  end
end
