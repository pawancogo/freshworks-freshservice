# frozen_string_literal: true

module Scripts
  class StopMigrations < BaseWorker
    sidekiq_options queue: :stop_migrations

    def perform(args)
      args.deep_symbolize_keys!
      result = args.slice(:code_id, :user, :stop_temporarily, :region, :reason, :stop_all_migration)
      begin
        killed_migration_ids = kill_migration_jobs(args)
        result[:kill_status] = 'success'
        result[:killed_migration_ids] = killed_migration_ids || []
      rescue => e
        result[:kill_status] = 'failed'
        result[:failure_reason] = "#{e.class} - #{e.message}"
        Rails.logger.info "Error in stop migration => #{e.class} - #{e.message}, Backtrace => #{e.backtrace}"
      ensure
        response = Fdadmin::ApiCallsToFreshopsAdmin.make_api_request_to_freshops_admin(:post, result, '/fs_migration_run/update_killed_jobs')
        Rails.logger.info "Update to freshops admin for stop migration #{args.inspect}, status: #{response.code}, body: #{response.body}"
      end
    end

    private

    def get_migration_kill_jobs(args)
      queue, class_name = get_queue_class(args)
      job_list = []
      Sidekiq::Workers.new.each do |process_id, _thread_id, work|
        if work['queue'] == queue && work['payload']['class'] == class_name && work['payload']['args'].first['code_id'] == args[:code_id]
          migration_run_id = work['payload']['args'].first['id']
          migration_shard = work['payload']['args'].first['shard']
          key_hash = {migration_run_id: migration_run_id, migration_shard: migration_shard, process: process_id, queue: work['queue']}
          job_list << key_hash if verify_job_to_kill_matching(args, migration_run_id, migration_shard)
        end
      end
      return job_list
    end

    def verify_job_to_kill_matching(args, migration_run_id, migration_shard)
      (args[:migration_run_id].present? && migration_run_id == args[:migration_run_id]) || (args[:migration_shard].present? && args[:migration_shard].include?(migration_shard)) || (args[:stop_all_migration].present?)
    end

    def remove_from_enqueued_jobs(args)
      removed_enqueued_ids = []
      queue, class_name = get_queue_class(args)
      Sidekiq::Queue.new(queue).each do |job|
        if job.klass == class_name && job.args.first['code_id'] == args[:code_id]
          if verify_job_to_kill_matching(args, job.args.first['id'], job.args.first['shard'])
            removed_enqueued_ids << job.args.first['id']
            job.delete
          end
        end
      end
      return removed_enqueued_ids
    end

    def get_queue_class(args)
      args[:lhm_migration] ? [SidekiqMigrationQueue::LHM_MIG_QUEUE, SidekiqMigrationQueue::RUN_LHM_MIGRATION_CLASS] : [SidekiqMigrationQueue::ADHOC_MIG_QUEUE, SidekiqMigrationQueue::RUN_HEAVY_MIGRATION_CLASS]
    end

    def kill_migration_jobs(args)
      job_list = get_migration_kill_jobs(args)
      removed_enqueued_ids = remove_from_enqueued_jobs(args)
      Rails.logger.info "Job List for Stop Migration => #{job_list.inspect}, removed_enqueued_ids => #{removed_enqueued_ids.inspect}"
      @killed_migration_ids = []
      @stopped_process = []
      sr = nil
      Sidekiq.redis { |c| sr = c }
      job_list.each do |hsh|
        pname = hsh[:process]
        qname = hsh[:queue]
        migration_id = hsh[:migration_run_id]
        rd = sr.lrange("queue:sq|#{pname}|#{qname}", 0, -1)
        if rd.empty?
          Rails.logger.info "No job found for kill - #{migration_id} - #{pname} - #{qname}"
          @killed_migration_ids << migration_id if @stopped_process.include?(pname)
        else
          remove_from_superfetch(sr, rd, migration_id, pname, qname)
        end
      end
      return (@killed_migration_ids + removed_enqueued_ids)
    end

    def remove_from_superfetch(redis, job, migration_id, pname, qname)
      job.each_with_index do |dat, indx|
        if migration_id == JSON.parse(dat)['args'].first['id']
          redis.lrem("queue:sq|#{pname}|#{qname}", 0, job[indx])
          process = Sidekiq::Process.new('identity' => pname)
          process.stop!
          @killed_migration_ids << migration_id unless @killed_migration_ids.include?(migration_id)
          @stopped_process << pname unless @stopped_process.include?(pname)
        end
      end
    end
  end
end
