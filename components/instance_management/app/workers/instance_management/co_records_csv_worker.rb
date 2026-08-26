# frozen_string_literal: true
# rubocop:disable all
module InstanceManagement
  class CoRecordsCsvWorker < BaseWorker
    sidekiq_options queue: :im_co_record_clone, retry: 0

    INT_MAX = 900
    INT_MIN = 120
    CONCURRENCY = 10
    TIMEOUT = 43200
    RETRIES = 3
    STAGES = {
      pass0: 0,
      pass1: 1,
    }

    def init(args)
      validations = [args[:import_uid], args[:source_account_id], args[:target_account_id], args[:stage], STAGES.value?(args[:stage])]
      validations.any?(&:blank?) && (return false)

      @import_uid = args[:import_uid]
      @source_account_id = args[:source_account_id]
      @target_account_id = args[:target_account_id]
      @stage = args[:stage]

      @tags = [self.class.name.demodulize, @import_uid]
      reg_key = 'CO_REC_CSV_CON'
      acc_key = "#{reg_key}:#{Account.current.id}"
      @concurrency = (
        BaseRedis.get_key(acc_key).presence ||
        BaseRedis.get_key(reg_key).presence ||
        args[:concurrency].presence ||
        CONCURRENCY
      ).to_i
      @etas = []
      ::Utils::TaggedLogger.info("concurrency = #{@concurrency}", *@tags)

      @csv_files_processing_s3_paths = self.class.csv_files_processing_s3_paths(@source_account_id, @target_account_id, @import_uid)
      @csv_files_processing_tmp_path = "#{Rails.root}/tmp/co_records_import/#{@source_account_id}_#{@target_account_id}/#{@import_uid}"
      FileUtils.mkdir_p(@csv_files_processing_tmp_path)

      true
    end

    def perform(args)
      ok = init(args)
      ok || (::Utils::TaggedLogger.info("message = missing or incorrect argument(s) | arguments = #{args}", *@tags) && return)

      # :nocov:
      case @stage
      when STAGES[:pass0]
        exec_pass0
      when STAGES[:pass1]
        exec_pass1
      end
      # :nocov:
    rescue => e
      ::Utils::TaggedLogger.info("exception message = #{e.message}", *@tags, nrel: 1)
      ::Utils::TaggedLogger.info("exception args = #{args}", *@tags)
      ::Utils::TaggedLogger.info("exception backtrace = #{e.backtrace}", *@tags)
    end

    def exec_pass0
      pass_meta, pending_entities = process_jobs(@csv_files_processing_s3_paths[:s3_csv_processing_pass0_meta])

      (pending_entities.size > 0) && schedule_next(STAGES[:pass0]) && update_import_status('completed') && return

      check_incomplete(pass_meta)

      pass_meta['relationship_fields'].blank? &&
        ::Utils::TaggedLogger.info('message = pass 0 completed (relationship fields absent)', 'checkpoint', 'end', *@tags) &&
        return

      ::Utils::TaggedLogger.info('message = pass 0 relationship fields processing started', 'checkpoint', *@tags)

      # create csv files for entities with relationship fields
      ip = {
        source_account_id: @source_account_id,
        target_account_id: @target_account_id,
        api_name_lego_entiy_hsh: {},
        import_uid: @import_uid,
      }
      importer = InstanceManagement::Modules::Utils::CoRecordImporter.new(ip)

      pass_meta['mandatory_relationship_fields'] ||= {}
      pass_meta['relationship_fields'] ||= {}
      importer.safe_send(:update_relationship_records, pass_meta['mandatory_relationship_fields'], pass_meta['relationship_fields'])

      ::Utils::TaggedLogger.info('message = pass 0 relationship fields processing completed and pass 1 started', 'checkpoint', *@tags)
      exec_pass1
    end

    def exec_pass1
      pass_meta, pending_entities = process_jobs(@csv_files_processing_s3_paths[:s3_csv_processing_pass1_meta])

      (pending_entities.size > 0) && schedule_next(STAGES[:pass1]) && return

      check_incomplete(pass_meta)

      ::Utils::TaggedLogger.info('message = pass 1 relationship fields processing started', 'checkpoint', *@tags)

      # mandate previously unmandated relationship fields
      pass_meta['relationship_fields'] ||= {}
      Account.current.business_objects.where(id: pass_meta['relationship_fields'].keys).each do |business_object|
        id_str = business_object.id.to_s
        pass_meta['mandatory_relationship_fields'] ||= {}
        pass_meta['mandatory_relationship_fields'][id_str] ||= []
        mf = pass_meta['mandatory_relationship_fields'][id_str]

        entity = business_object.lego_entity
        entity.fields.each do |field|
          mf.include?(field.name) && field.required = true
        end

        entity.save || ::Utils::TaggedLogger.info('message = unmandated fields could not be mandated again '\
            "| business_object_id = #{business_object.id} | errors = #{entity.errors.inspect}", *@tags)
      end

      update_import_status('completed')
      ::Utils::TaggedLogger.info('message = pass 1 relationship fields processing completed', 'checkpoint', 'end', *@tags)
    end

    # sample jobs data structure
    # {
    #   "40176108": [
    #     {
    #       "file_name": "1734194887412.csv",
    #       "status": "QUEUED",
    #       "ts": 1734195483783,
    #       "responses": [],
    #     }
    #   ],
    #   "40176107": [
    #     {
    #       "file_name": "1734195033621.csv",
    #       "status": "COMPLETED",
    #       "ts": 1734195556550,
    #       "responses": [],
    #       "job_id": "07371714-faad-446c-873f-79ef58c0604f",
    #     }
    #   ]
    # }

    def process_jobs(s3_meta_path)
      json_str = CloudAdapter::Storage.read(s3_meta_path, S3_CONFIG[:bucket])
      pass_meta = JSON.parse(json_str)

      check_retry_timeout(pass_meta)

      in_progress_data = check_in_progress(pass_meta)
      ok = check_concurrency(in_progress_data)
      in_progress_entities = in_progress_data.keys

      ok || (return [pass_meta, in_progress_entities])

      start_new(pass_meta, in_progress_entities)

      retry_on_error!(pass_meta) do
        CloudAdapter::Storage.store(s3_meta_path, pass_meta.to_json, S3_CONFIG[:bucket])
      end
      [pass_meta, get_pending(pass_meta)]
    end

    def check_retry_timeout(pass_meta)
      pass_meta['csvs'].each do |_, jobs|
        in_progress_found = false
        jobs.each do |job|
          (job['status'] == 'QUEUED') &&
            check_timeout!(job)

          (job['status'] == 'IN_PROGRESS') ||
            next

          check_timeout!(job)
          in_progress_found = true
          break
        end

        jobs.each do |job|
          (job['status'] == 'ERROR' && can_retry?(job)) ||
            next

          job['job_id'] || (
            (job['status'] = 'QUEUED') &&
            next
          )

          # to ensure no more than 1 job is in progress for an entity
          in_progress_found || (
            (job['status'] = 'IN_PROGRESS') &&
            (in_progress_found = true)
          )
        end
      end
    end

    def check_in_progress(pass_meta)
      pass_meta['csvs'].each_with_object({}) do |(entity_id, jobs), out|
        jobs.each do |job|
          (job['status'] == 'IN_PROGRESS') ||
            next

          code, response = get_upsert_status(entity_id, job)
          (code == 200) || (
              (job['status'] = 'ERROR') &&
              (job['responses'] << response) &&
              ::Utils::TaggedLogger.info("message = job status check failed with #{code} | entity_id = #{entity_id} | response = #{response}", *@tags) &&
              next
            )

          case response['status']
          when 'COMPLETED'
            job['status'] = 'COMPLETED'

            s = ((DateTime.now.strftime('%Q').to_i-job['ts']).to_f/1000).ceil
            ::Utils::TaggedLogger.info("message = job completed | time_taken = #{s} seconds | entity_id = #{entity_id} | job = #{job}", *@tags)

          when 'QUEUED', 'IN_PROGRESS'
            out[entity_id] ||= 0
            out[entity_id] += 1

            elapsed = (DateTime.now.strftime('%Q').to_i-job['ts']).to_f/1000
            t = response['total_no_of_records'].to_i
            s = response['no_of_records_created'].to_i + response['no_of_records_updated'].to_i

            o = [INT_MIN]
            (s > 0) && (o << (elapsed/s * (t-s)).ceil)
            @etas << o.max

          else
            job['status'] = 'ERROR'
            job['responses'] << response
            ::Utils::TaggedLogger.info("message = unknown job status | entity_id = #{entity_id} | response = #{response}", *@tags)
          end
        end
      end
    end

    def check_concurrency(in_progress_data)
      more_than_one_csv = in_progress_data.values.detect { |i| i > 1 }
      (in_progress_data.keys.size <= @concurrency && !more_than_one_csv) &&
        (return true)

      message = 'message = number of csvs in progress exceed the configured limit '
      ::Utils::TaggedLogger.info(message, *@tags, nrel: 1)
      ::Utils::TaggedLogger.info("limit = #{@concurrency} | in_progress_data = #{in_progress_data.size}", *@tags)
      false
    end

    def get_pending(pass_meta)
      pass_meta['csvs'].each_with_object([]) do |(entity_id, jobs), out|
        c = 0
        jobs.each do |job|
          case job['status']
          when 'IN_PROGRESS', 'QUEUED'
            c += 1
          when 'ERROR'
            can_retry?(job) &&
              c += 1
          end
        end
        (c > 0) &&
          (out << entity_id)
      end
    end

    def start_new(pass_meta, in_progress_entities)
      (in_progress_entities.size >= @concurrency) &&
        return

      pass_meta['csvs'].each do |entity_id, jobs|
        (in_progress_entities.size >= @concurrency) &&
          break

        in_progress_entities.include?(entity_id) &&
          next

        jobs.each do |job|
          (job['status'] == 'QUEUED') ||
            next

          code, response = upsert(entity_id, job, pass_meta['s3_base_path'])
          case code
          when 200
            job['status'] = 'IN_PROGRESS'
            job['job_id'] = response['job_id']
            job['ts'] = DateTime.now.strftime('%Q').to_i
            in_progress_entities << entity_id

            ::Utils::TaggedLogger.info("message = job enqueued | entity_id = #{entity_id} | job = #{job}", *@tags)
            sleep(2) # for throttling upserts
            break

          when 400
            # exact LEGO message "Another upsert job on the same entity is in progress"
            (response['message'].to_s =~ /is in progress/i) && (in_progress_entities << entity_id) && break

            job['status'] = 'INVALID'
            job['responses'] << response
            ::Utils::TaggedLogger.info("message = job enqueue failed with 400 | entity_id = #{entity_id} | response = #{response}", *@tags)

          else
            job['status'] = 'ERROR'
            job['responses'] << response
            ::Utils::TaggedLogger.info("message = job enqueue failed with #{code} | entity_id = #{entity_id} | response = #{response}", *@tags)
          end
        end
      end
    end

    def schedule_next(stage)
      skp = {
        account_id: Account.current.id,
        source_account_id: @source_account_id,
        target_account_id: @target_account_id,
        import_uid: @import_uid,
        concurrency: @concurrency,
        stage: stage,
      }
      int = @etas.min || INT_MIN
      (int > INT_MAX) && (int = INT_MAX)
      at = int.seconds.from_now

      jid = SidekiqWorker.enqueue_at(at, ::InstanceManagement::CoRecordsCsvWorker, skp)
      ::Utils::TaggedLogger.info("message = next job scheduled for pass #{stage} | int = #{int} | at = #{at} | jid = #{jid}",
        'checkpoint', *@tags)
      jid
    end

    def upsert(entity_id, job, s3_base_path)
      f = nil
      s3_path = "#{s3_base_path}/#{job['file_name']}"
      tmp_path = "#{@csv_files_processing_tmp_path}/#{job['file_name']}"

      File.exist?(tmp_path) &&
        FileUtils.rm_rf(tmp_path)
      CloudAdapter::Storage.download_object_to_disk(s3_path, S3_CONFIG[:bucket], tmp_path)
      f = File.open(tmp_path)

      headers = Lego::LegoEntity.safe_send(:request_headers)
      payload = {file: f}
      url = "#{LEGO_CONFIG['lego_url']}/#{entity_id}/records/upsert"

      response = RestClient.post(url, payload, headers)
      [response.code, self.class.safe_json_parse(response.body)]
    rescue RestClient::ExceptionWithResponse => e
      response = e.response
      [response.code, self.class.safe_json_parse(response.body)]
    rescue => e
      ::Utils::TaggedLogger.info("exception message = #{e.message}", *@tags)
      ::Utils::TaggedLogger.info("exception backtrace = #{e.backtrace}", *@tags)

      [500, {'message' => "LEGO upsert request not sent due to '#{e.message}'"}]
    ensure
      f.try(:close)
    end

    def get_upsert_status(entity_id, job)
      headers = Lego::LegoEntity.safe_send(:request_headers)
      url = "#{LEGO_CONFIG['lego_url']}/#{entity_id}/records/upserts/#{job['job_id']}/status?service.name=#{LEGO_CONFIG['product_name']}"

      response = RestClient.get(url, headers)
      [response.code, self.class.safe_json_parse(response.body)]
    rescue RestClient::ExceptionWithResponse => e
      response = e.response
      [response.code, self.class.safe_json_parse(response.body)]
    rescue => e
      ::Utils::TaggedLogger.info("exception message = #{e.message}", *@tags)
      ::Utils::TaggedLogger.info("exception backtrace = #{e.backtrace}", *@tags)

      [500, {'message' => "LEGO upsert status request not sent due to '#{e.message}'"}]
    end

    def check_incomplete(pass_meta)
      jobs = pass_meta['csvs'].each_with_object({}) do |(entity_id, jobs), out|
        jobs.each do |job|
          %w[INVALID ERROR].include?(job['status']) || next

          out[entity_id] ||= []
          out[entity_id] << job
        end
      end

      jobs.blank? && (return jobs)

      ::Utils::TaggedLogger.info('message = incomplete jobs found', *@tags, nrel: 1)
      ::Utils::TaggedLogger.info("jobs = #{jobs}", *@tags)
      jobs
    end

    def retry_on_error!(pass_meta)
      wait_times = [1, 2, 4]
      retry_count = 0
      begin
        yield
      rescue => e
        (retry_count >= wait_times.size) &&
          ::Utils::TaggedLogger.info('message = meta could not be saved to s3', *@tags) &&
          ::Utils::TaggedLogger.info("meta = #{pass_meta}", *@tags) &&
          raise

        wt = wait_times[retry_count]
        retry_count += 1
        ::Utils::TaggedLogger.info("exception rescued | message = #{e.message.inspect}", 'retry', "count=#{retry_count}", "sleep=#{wt}", *@tags)
        sleep(wt)
        retry
      end
    end

    def can_retry?(job)
      job['responses'].size <= RETRIES
    end

    def check_timeout!(job)
      elapsed = ((DateTime.now.strftime('%Q').to_i-job['ts']).to_f/1000).ceil
      (elapsed < TIMEOUT) && return

      message = 'job processing timeout'
      ::Utils::TaggedLogger.info("message = #{message}", *@tags)
      ::Utils::TaggedLogger.info("job = #{job}", *@tags)
      raise(message)
    end

    def self.safe_json_parse(json_str)
      json_str.blank? && (return {})

      begin
        JSON.parse(json_str)
      rescue => e
        message = 'json could not be parsed'
        ::Utils::TaggedLogger.info("message = #{message}", *@tags, nrel: 1)
        ::Utils::TaggedLogger.info("message = #{message} | json = #{json_str.inspect}", *@tags)
        {'message' => message}
      end
    end

    def self.csv_files_processing_s3_paths(source_account_id, target_account_id, import_uid)
      csv_files_processing_s3_base_path = "co_records_export/#{source_account_id}_#{target_account_id}/#{import_uid}"
      {
        s3_csv_processing_pass0:      csv_files_processing_s3_base_path + '/csv_processing_pass0',
        s3_csv_processing_pass0_meta: csv_files_processing_s3_base_path + '/csv_processing_pass0/meta.json',
        s3_csv_processing_pass1:      csv_files_processing_s3_base_path + '/csv_processing_pass1',
        s3_csv_processing_pass1_meta: csv_files_processing_s3_base_path + '/csv_processing_pass1/meta.json',
      }
    end

    # utility method for debugging in console
    # :nocov:
    def self.get_s3_metadata(source_account_id, target_account_id, import_uid)
      s3_paths = csv_files_processing_s3_paths(source_account_id, target_account_id, import_uid)
      out = []

      json_str = ''
      CloudAdapter::Storage.exists?(s3_paths[:s3_csv_processing_pass0_meta], S3_CONFIG[:bucket]) &&
        (json_str = CloudAdapter::Storage.read(s3_paths[:s3_csv_processing_pass0_meta], S3_CONFIG[:bucket])) &&
        (out << safe_json_parse(json_str))

      json_str = ''
      CloudAdapter::Storage.exists?(s3_paths[:s3_csv_processing_pass1_meta], S3_CONFIG[:bucket]) &&
        (json_str = CloudAdapter::Storage.read(s3_paths[:s3_csv_processing_pass1_meta], S3_CONFIG[:bucket])) &&
        (out << safe_json_parse(json_str))

      out
    end
    # :nocov:

    def update_import_status(status)
      cs = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account])
      cs.presence || return

      cs.additional_data ||= {}
      cs.additional_data[:co_records_import_status] = status
      cs.update_columns(additional_data: cs.additional_data)
      true
    end
  end
end
# rubocop:disable all
