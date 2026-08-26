# frozen_string_literal: true

module Scripts
  class RunLhmMigrations < BaseWorker
    class AlreadyMigrationRunning < StandardError
      def initialize(msg = 'Already Migration Running for this RDS instance')
        super
      end
    end

    sidekiq_options queue: :lhm_migration

    # args => {code_path: 's3://fs-supreme/sghshv/34.rb', shard: 'shard_1', code_id: 123, id: 1, region: 'US'}
    # we will eval the code and run the script passing the args and at the end we will make API call to freshops admin to update the run status
    def perform(args)
      args.deep_symbolize_keys!
      running = false
      rds_instance = args[:rds_instance]
      begin
        raise Scripts::RunLhmMigrations::AlreadyMigrationRunning unless $redis_others.sadd("FS_LHM_MIGRATION_#{rds_instance}", true)
        raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(args[:shard])
        running = true
        args = run_migrations(args)
      rescue Exception => e
        error_class = e.class
        error_message = e.message
        Rails.logger.info("#{lhm_log_prefix(args)} Migration run ID: #{args[:id]}, File: #{args[:code_path]}, Error: #{error_class} - #{error_message}, Backtrace => #{e.backtrace}")
        if error_class == Sidekiq::Shutdown
          args[:script_state] = 'skip'
          $redis_others.srem("FS_LHM_MIGRATION_#{rds_instance}", true)
          raise e
        else
          args.deep_merge!({script_state: 'failed', failure_reason: "#{error_class} - #{error_message}"})
        end
      ensure
        begin
          run_ensure_block(args)
        rescue StandardError => ensure_err
          Rails.logger.error("#{lhm_log_prefix(args)} run_ensure_block failed rds=#{rds_instance}: #{ensure_err.class} - #{ensure_err.message}")
        ensure
          $redis_others.srem("FS_LHM_MIGRATION_#{rds_instance}", true) if running
        end
      end
    end

    private

    # Haystack-friendly prefix: search "LHM" or "code_id=<n>" or "run_id=<n>"
    def lhm_log_prefix(args)
      "[LHM code_id=#{args[:code_id]} run_id=#{args[:id]} rds=#{args[:rds_instance]}]"
    end

    def run_ensure_block(args)
      return unless %w(success failed).include?(args[:script_state])
      response = Fdadmin::ApiCallsToFreshopsAdmin.make_api_request_to_freshops_admin(:post, args, '/fs_migration_run/update_status')
      if response.respond_to?(:code)
        Rails.logger.info("#{lhm_log_prefix(args)} Freshops update_status args=#{args.inspect} status=#{response.code} body=#{response.body}")
      else
        Rails.logger.error("#{lhm_log_prefix(args)} Freshops update_status returned no response rds=#{args[:rds_instance]} state=#{args[:script_state]}")
      end
    end

    def run_migrations(args)
      value = args[:code_path].gsub!('s3://', '').split('/')
      bucket_name = value.shift
      s3_path = value.join('/')
      eval(CloudAdapter::Storage.read(s3_path, bucket_name, {region: PodConfig['GLOBAL_REGION']}))
      args[:stride] = args[:stride].to_i
      args[:throttle] = args[:throttle].to_i
      RunMigrations.run_script(args)
      args[:script_state] = 'success'
      return args
    end
  end
end
