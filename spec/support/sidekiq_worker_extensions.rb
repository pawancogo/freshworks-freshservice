# frozen_string_literal: true

# Sidekiq Worker extensions for test environment
# This ensures consistent argument handling between controller and integration specs
module Spec
  module Support
    module SidekiqWorkerExtensions
      def self.included(_base)
        Sidekiq::Worker::ClassMethods.class_eval do
          def execute_job(worker, args)
            args[0].symbolize_keys! # Add middleware if needed
            worker.perform(*args)
            # resetting the email config upon worker job completion since worker set's it to send email via custom mailbox.
            ActionMailer::Base.unset_email_config
          end
        end
      end
    end
  end
end

# Include the extensions in RSpec configuration
RSpec.configure do |config|
  config.include Spec::Support::SidekiqWorkerExtensions
end
