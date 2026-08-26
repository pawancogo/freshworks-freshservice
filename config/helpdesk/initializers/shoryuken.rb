# frozen_string_literal: true

Shoryuken::EnvironmentLoader.setup_options(config_file: Rails.root.join('config/shoryuken.yml')) if Rails.env.development?

# https://github.com/phstc/shoryuken/wiki/Configure-the-AWS-Client
Shoryuken.sqs_client = $sqs_client

require Rails.root.join('lib/middleware/shoryuken/server/reset_thread')
require Rails.root.join('lib/middleware/shoryuken/server/belongs_to_account')
require Rails.root.join('lib/middleware/shoryuken/server/with_acts_as_tenant')
require Rails.root.join('lib/middleware/shoryuken/server/job_details_logger')
require Rails.root.join('lib/middleware/shoryuken/server/workflow_trigger_context')
Shoryuken.configure_server do |config|
  config.server_middleware do |chain|
    chain.add PrometheusExporter::Instrumentation::Shoryuken unless EnvHelper.skip_prometheus?
    chain.add Middleware::Shoryuken::Server::ResetThread
    chain.add Middleware::Shoryuken::Server::BelongsToAccount, ignore: [
      'Shoryuken::MailboxWorker'
    ]
    chain.add Middleware::Shoryuken::Server::WithActsAsTenant, ignore: [
      'Shoryuken::MailboxWorker'
    ]
    chain.add Middleware::Shoryuken::Server::JobDetailsLogger
    chain.add Middleware::Shoryuken::Server::WorkflowTriggerContext, ignore: [
      'Shoryuken::MailboxWorker'
    ]
  end
  config.on :startup do
    PrometheusExporter::Instrumentation::Process.start type: 'shoryuken' unless EnvHelper.skip_prometheus?
  end
end

# Ref: https://github.com/ruby-shoryuken/shoryuken/blob/v5.0.4/lib/shoryuken/environment_loader.rb#L141-L160
# Paching to log and raise error during shoryuken init
module Shoryuken
  class EnvironmentLoader
    def validate_queues
      return Shoryuken.logger.warn { 'No queues supplied' } if Shoryuken.ungrouped_queues.empty?

      non_existent_queues = []

      Shoryuken.ungrouped_queues.uniq.each do |queue|
        begin
          Shoryuken::Client.queues(queue)
        rescue Aws::Errors::NoSuchEndpointError, Aws::SQS::Errors::NonExistentQueue => e
          message = "SQS Queue #{queue} does not exist"
          Rails.logger.error "Shoryuken init failure: #{message}"
          NewRelic::Agent.notice_error(e, description: message)
          non_existent_queues << queue
        end
      end

      return if non_existent_queues.none?

      raise(
        ArgumentError,
        "The specified queue(s) #{non_existent_queues.join(', ')} do not exist.\nTry 'shoryuken sqs create QUEUE-NAME' for creating a queue with default settings"
      )
    end
  end

  module Worker
    class DefaultExecutor
      class << self
        def perform_in(worker_class, interval, body, options = {})
          interval = interval.to_f
          now = Time.now.to_f
          ts = (interval < 1_000_000_000) ? (now + interval).to_f : interval
          delay = (ts - now).ceil
          delay = 15 * 60 if delay > 15 * 60
          worker_class.perform_async(body, options.merge(delay_seconds: delay))
        end
      end
    end
  end
end
