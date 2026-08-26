# frozen_string_literal: true

module Scripts
  class RunHeavyMigrations < BaseWorker
    class EnqueuedJobCountHighError < StandardError
      def initialize(msg = 'More number of enqueued jobs')
        super
      end
    end
    sidekiq_options queue: :adhoc_backend_migration

    # args => {code_path: 's3://fs-supreme/sghshv/34.rb', shard: 'shard_1', code_id: 123, id: 1, region: 'US', from_account_id: 12, to_account_id: 13, from_entity_id, 12, to_entity_id: 14}
    # we will eval the code and run the script passing the args and at the end we will make API call to freshops admin to update the run status
    def perform(args)
      args.deep_symbolize_keys!
      begin
        args = run_migrations(args)
      rescue Exception => e
        Rails.logger.info("Migration run ID : #{args[:id]}, File: #{args[:code_path]}, Error: #{e.class} - #{e.message}, Backtrace => #{e.backtrace}")
        if e.class == Sidekiq::Shutdown
          args[:script_state] = 'skip'
          raise e
        else
          args.deep_merge!({script_state: 'failed', failure_reason: "#{e.class} - #{e.message}"})
        end
      ensure
        run_ensure_block(args)
      end
    end

    private

    def run_ensure_block(args)
      return unless %w(success failed).include?(args[:script_state])
      response = Fdadmin::ApiCallsToFreshopsAdmin.make_api_request_to_freshops_admin(:post, args, '/fs_migration_run/update_status')
      Rails.logger.info "Update to freshops admin for #{args.inspect}, status: #{response.code}, body: #{response.body}"
    end

    def run_migrations(args)
      verify_enqueued_jobs_count
      verify_db_bottleneck(args[:shard])
      value = args[:code_path].gsub!('s3://', '').split('/')
      bucket_name = value.shift
      s3_path = value.join('/')
      eval(CloudAdapter::Storage.read(s3_path, bucket_name, {region: PodConfig['GLOBAL_REGION']}))
      RunMigrations.run_script(args)
      args[:script_state] = 'success'
      return args
    end

    # This method is to verify if any spike in enqueued jobs count in adhoc migration queue or downstream migration queue
    def verify_enqueued_jobs_count
      max_jobs_present_backend_mig_queue = Sidekiq::Queue.new(SidekiqMigrationQueue::ADHOC_MIG_QUEUE).size > BaseRedis.get_key(Redis::RedisKeys::MIGRATION_QUEUE_MAX_SIZE).to_i
      max_jobs_present_downstream_mig_queue = Sidekiq::Queue.new(SidekiqMigrationQueue::ADHOC_DWNSTRM_QUEUE).size > BaseRedis.get_key(Redis::RedisKeys::DOWNSTREAM_MIGRATION_QUEUE_MAX_SIZE).to_i
      raise Scripts::RunHeavyMigrations::EnqueuedJobCountHighError if max_jobs_present_backend_mig_queue || max_jobs_present_downstream_mig_queue
    end

    # Verifies if db bottleneck key is present and raises error
    def verify_db_bottleneck(shard)
      raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard)
    end
  end
end
