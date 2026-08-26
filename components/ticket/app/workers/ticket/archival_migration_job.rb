# frozen_string_literal: true
# :nocov:
module Ticket
  class ArchivalMigrationJob < BaseWorker
    include Archival::ArchivalConstants

    QUEUE = ENV['RAILS_ENV'].eql?('production') ? :adhoc_backend_migration : :es_v2_trial
    sidekiq_options queue: QUEUE, retry: 3

    MAX_TICKETS_PER_JOB = 50000
    MAX_EXCEPTION_THRESHOLD = 100
    RECORD_BATCH_SIZE = 500
    SLEEP = 3
    STOP_EXECUTION_KEY = 'ArchivalMigrationJob_STOP_EXECUTION_KEY:%{script_no}'
    PROCESSED_WORKSPACE_IDS = 'ArchivalMigrationJob_PRCSD_WKS_IDS:%{account_id}'
    BOTTLE_NECK_SLEEP_INTERVAL_KEY = 'ArchivalMigrationJob_BN_SLEEP_INT'
    ARCHIVAL_MAX_REMAINING_TICKETS = 1000
    BOTTLE_NECK_DEFAULT_SLEEP_INTERVAL = 25

    # rubocop:disable Metrics/AbcSize
    # rubocop:disable Metrics/CyclomaticComplexity
    # rubocop:disable Metrics/PerceivedComplexity
    # rubocop:disable Metrics/MethodLength
    def perform(args)
      current_account_id = args[:current_account_id] || args[:account_ids].first
      Rails.logger.info "ArchivalMigrationJob script_no: #{args[:script_no]}, current_account_id : #{current_account_id}, : account_ids : #{args[:account_ids]} "
      args[:account_ids] = [current_account_id] if args[:account_ids].blank?
      # sharding_proc(shard_name, current_account_id) do
      shard_name = args[:shard_name] || ShardMapping.lookup_with_account_id(current_account_id)&.shard_name
      Rails.logger.info "ArchivalMigrationJob script_no: #{args[:script_no]}, shard_name : #{shard_name}"
      Sharding.run_on_shard(shard_name) do
        begin
          processed_ticket_count = 0
          enqueue_next_archival_job, force_termination, exception_threshold_breach = false, false, false
          last_archive_ticket_id_of_job = 0
          account = Account.where(id: current_account_id).first&.make_current
          Rails.logger.info "ArchivalMigrationJob account : #{account} && account.ticket_archival? : #{account&.ticket_archival?} && account.old_tickets_archived? : #{account&.old_tickets_archived?} script_no: #{args[:script_no]}"
          process_remaining_accounts(current_account_id, args[:account_ids], shard_name, args[:script_no]) and return unless account && account.ticket_archival? && !account.old_tickets_archived?
          exception_ticket_count = 0
          config_data = Config.archival
          Rails.logger.info "ArchivalMigrationJob proceeding with min max #{current_account_id}"
          archive_period = (config_data&.config && config_data.config[:archive_ticket_after]) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD
          archival_condition = "updated_at < '#{archive_period.months.ago}' and status = #{::Ticket::TicketField::TicketStatus::CLOSED} and deleted = false and spam = false"
          args[:from_ticket_id] = account.tickets.where(archival_condition).minimum(:id) if args[:from_ticket_id].to_i.eql?(0)
          args[:to_ticket_id] = account.tickets.where(archival_condition).maximum(:id) if args[:to_ticket_id].to_i.eql?(0)
          Rails.logger.info "ArchivalMigrationJob account: #{current_account_id} min : #{args[:from_ticket_id]} max : #{args[:to_ticket_id]}"
          process_remaining_accounts(current_account_id, args[:account_ids], shard_name, args[:script_no]) and return if args[:from_ticket_id].blank? || args[:to_ticket_id].blank?
          exception_tickets_ids = []
          begin
            account.workspaces.each do |workspace|
              next if $redis_others.sismember(processed_workspace_ids_key(account.id), workspace.id)
              workspace.tickets.where(["id between #{args[:from_ticket_id]} and #{args[:to_ticket_id]}  and updated_at < '#{archive_period.months.ago}' and status = #{::Ticket::TicketField::TicketStatus::CLOSED} and deleted = false and spam = false"]).order(:updated_at).find_in_batches(batch_size: ticket_batch_size) do |tickets|
                tickets&.each do |ticket|
                  if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)
                    bottleneck_sleep = bottleneck_sleep_interval
                    Rails.logger.info("ArchivalMigrationJob InfraAlertProcessor::DbBottleneckError for shard : #{shard_name} for script_no: #{args[:script_no]} sleeping for #{bottleneck_sleep} minutes")
                    sleep(bottleneck_sleep.minutes)
                  end
                  start_time = Time.now.utc
                  Rails.logger.info "ArchivalMigrationJob Archival started : account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{start_time}, script_no : #{args[:script_no]}"
                  Rails.logger.info({job: 'ArchivalMigrationJob', account_id: account.id, ticket_id: ticket.id, archival_status: 'started', time: start_time, script_no: args[:script_no]}.to_json)

                  force_termination = true and break if $redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1)
                  next if ticket.major_incident?

                  archived_ticket = Archive::TicketWorker.new.perform({ ticket_id: ticket.id, stagger_downstream_payloads: args[:stagger_downstream_payloads]})
                  if archived_ticket.nil? || !archived_ticket
                    exception_ticket_count += 1
                    exception_tickets_ids << ticket.id
                    Rails.logger.info "ArchivalMigrationJob Exception found for ticket id : #{ticket.id} script_no: #{args[:script_no]}"
                  else
                    last_archive_ticket_id_of_job = ticket.id
                    processed_ticket_count += 1
                  end

                  end_time = Time.now.utc
                  Rails.logger.info "ArchivalMigrationJob Archival finished: account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{Time.zone.now}, benchmark_time=#{end_time - start_time}, script_no : #{args[:script_no]}"
                  Rails.logger.info({job: 'ArchivalMigrationJob', account_id: account.id, ticket_id: ticket.id, archival_status: 'finished', time: Time.now.utc, archival_time: end_time - start_time, script_no: args[:script_no]}.to_json)

                  exception_threshold_breach = true and break if exception_ticket_count >= max_exception_threshold
                end

                force_termination = true and break if $redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1)
                send_email(account.id, exception_tickets_ids) && break if exception_threshold_breach
                sleep_val = (BaseRedis.get_key(Redis::RedisKeys::STOP_LEGO_SYNC_REDIS_FLAG).presence || SLEEP).to_i
                sleep(sleep_val) if sleep_val > 0
                force_termination = true if sleep_val.to_i == -1
                if processed_ticket_count >= max_tickets_per_job
                  enqueue_next_archival_job = true
                  current_account_id = account.id
                end
                break if force_termination || enqueue_next_archival_job
              end
              force_termination = true if !force_termination && ($redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1) || BaseRedis.get_key(Redis::RedisKeys::STOP_LEGO_SYNC_REDIS_FLAG).to_i.eql?(-1))
              $redis_others.sadd(processed_workspace_ids_key(account.id), workspace.id) if !force_termination && !enqueue_next_archival_job
              break if force_termination || exception_threshold_breach || enqueue_next_archival_job
            end
          rescue => e
            Rails.logger.info "ArchivalMigrationJob Exception on Ticket archival :: Shard Name - #{shard_name} Account ID - #{account.id} :: Exception Message - #{e.message} :: script_no: #{args[:script_no]}"
            Rails.logger.info({job: 'ArchivalMigrationJob', account_id: account.id, script_no: args[:script_no], shard: shard_name, error: 'true', error_message: e.message}.to_json)
            NewRelic::Agent.notice_error(e, description: "Exception on Ticket archival :: Shard Name - #{shard_name} Account ID - #{account.id} :: Exception Message - #{e.message} :: script_no: #{args[:script_no]}")
          end
          if !force_termination
            if !enqueue_next_archival_job # current_account_id completely migrated or paused due to error threshold breach
              account.enable_old_tickets_archived! if enable_old_tickets_archived?(account, archive_period.months.ago)
              last_archive_ticket_id_of_job, args[:to_ticket_id] = nil, nil
              args[:account_ids] = acc_input_without_curr_acc(current_account_id, args[:account_ids])
              $redis_others.del(processed_workspace_ids_key(account.id))
              Rails.logger.info("ArchivalMigrationJob Archival of account : #{current_account_id} is over or exception threshold breached? : #{exception_ticket_count >= max_exception_threshold}. Proceeding with the remaining accounts : #{args[:account_ids]} script_no : #{args[:script_no]}")
            end
            if args[:account_ids].present?
              # job_id = GlobalSidekiqWorker.enqueue(Ticket::ArchivalMigrationJob, { shard_name: shard_name, script_no: args[:script_no], account_ids: args[:account_ids], from_ticket_id: last_archive_ticket_id_of_job, to_ticket_id: args[:to_ticket_id]})
              Rails.logger.info("ArchivalMigrationJob enqueue job - #{last_archive_ticket_id_of_job} ----- #{args[:to_ticket_id]} --- Script No -- #{args[:script_no]}")
              job_id = Ticket::ArchivalMigrationJob.new.perform({ shard_name: shard_name, script_no: args[:script_no], account_ids: args[:account_ids], from_ticket_id: last_archive_ticket_id_of_job, to_ticket_id: args[:to_ticket_id]})
            end
          end
        rescue Exception => e
          Rails.logger.info("ArchivalMigrationJob exception for script_no: #{args[:script_no]} is #{e.message} : #{e.backtrace}")
        end
      end
    end
    # rubocop:enable Metrics/AbcSize
    # rubocop:enable Metrics/CyclomaticComplexity
    # rubocop:enable Metrics/PerceivedComplexity
    # rubocop:enable Metrics/MethodLength

    private

    def process_remaining_accounts(current_account, accounts_to_be_processed, shard_name, script_no)
      account_ids = acc_input_without_curr_acc(current_account, accounts_to_be_processed)
      return if account_ids.blank?
      # job_id =  GlobalSidekiqWorker.enqueue(Ticket::ArchivalMigrationJob, { shard_name: shard_name, script_no: script_no, account_ids: account_ids})
      job_id =  Ticket::ArchivalMigrationJob.new.perform({ shard_name: shard_name, script_no: script_no, account_ids: account_ids})
      Rails.logger.info("ArchivalMigrationJob : Skipping account id #{current_account} : Processing the remaining account_ids : #{account_ids} : with jid : #{job_id}")
    end

    def acc_input_without_curr_acc(current_account, accounts_to_be_processed)
      accounts_to_be_processed - [current_account]
    end

    def max_tickets_per_job
      @max_tickets_per_job ||= (BaseRedis.get_key(Redis::RedisKeys::MAX_TICKETS_PER_JOB)&.to_i || MAX_TICKETS_PER_JOB)
    end

    def max_exception_threshold
      @max_exception_threshold ||= (BaseRedis.get_key(Redis::RedisKeys::MAX_EXCEPTION_THRESHOLD)&.to_i || MAX_EXCEPTION_THRESHOLD)
    end

    def ticket_batch_size
      @ticket_batch_size ||= (BaseRedis.get_key(Redis::RedisKeys::RECORD_BATCH_SIZE)&.to_i || RECORD_BATCH_SIZE)
    end

    def max_remaining_tickets
      @max_remaining_tickets ||= (BaseRedis.get_key(Redis::RedisKeys::ARCHIVAL_MAX_REMAINING_TICKETS)&.to_i || ARCHIVAL_MAX_REMAINING_TICKETS)
    end

    def bottleneck_sleep_interval
      (BaseRedis.get_key(BOTTLE_NECK_SLEEP_INTERVAL_KEY)&.to_i || BOTTLE_NECK_DEFAULT_SLEEP_INTERVAL)
    end

    def stop_execution_key(script_num)
      STOP_EXECUTION_KEY % { script_no: script_num }
    end

    def processed_workspace_ids_key(account_id)
      PROCESSED_WORKSPACE_IDS % { account_id: account_id }
    end

    def cc_mails
      all_cc_entries = ['amala.ray@freshworks.com', 'himanshu.negi@freshworks.com', 'aravind.sivanandam@freshworks.com']
      cc_mails = BaseRedis.get_key(Redis::RedisKeys::ARCHIVE_CC_MAILS)
      all_cc_entries = all_cc_entries | JSON.parse(cc_mails) if cc_mails
      @cc_mails ||= all_cc_entries
    end

    def send_email(problematic_account_id, exception_tickets_ids)
      subject = 'Ticket archival: exception threshold is reached '
      content = "archiving tickets for account got failed: #{problematic_account_id}, pod: #{PodConfig['CURRENT_POD']}. Ticket ids : #{exception_tickets_ids}"
      Rails.logger.info "ArchivalMigrationJob #{content}"
      CustomMailer.post(to: 'venkataramanjaneyulu.evana@freshworks.com', cc: cc_mails, subject: subject, content: content).deliver_custom
    end

    def enable_old_tickets_archived?(account, archival_config_period)
      count = 0
      begin
        account.workspaces.each do |workspace|
          count += workspace.tickets.where("updated_at <= '#{archival_config_period}' and status = 5 and deleted = false and spam = false").count
        end
      rescue => e
        Rails.logger.info("ArchivalMigrationJob Exception while checking enable_old_tickets_archived? for account : #{account.id} #{e.message} : #{e.backtrace}")
        return false
      end
      Rails.logger.info("Enabling old_ticket_archived flag for #{account.id} as the remaining archivable ticket count is #{count} : max_remaining_tickets : #{max_remaining_tickets}") and return true if count < max_remaining_tickets
      false
    end
  end
end
