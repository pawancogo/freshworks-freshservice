# frozen_string_literal: true
module Ticket
  class LisaArchiveMigrationJob < BaseWorker
    include Archival::ArchivalConstants

    sidekiq_options queue: :adhoc_backend_migration, retry: 3

    MAX_TICKETS_PER_JOB = 50000
    MAX_EXCEPTION_THRESHOLD = 100
    RECORD_BATCH_SIZE = 500
    SLEEP = 3
    STOP_EXECUTION_KEY = 'STOP_EXECUTION_KEY:%{script_no}'

    def perform(args)
      shard_name = args[:shard_name]
      Sharding.run_on_shard(shard_name) do
        begin
          current_account_id = args[:current_account_id] || 0
          is_from_migration = args[:is_from_migration]
          processed_ticket_count = 0
          enqueue_next_archival_job = false
          last_archive_ticket_id_of_job = 0

          account = Account.fetch_by_id(current_account_id).make_current
          next unless account.ticket_archival? && (is_from_migration || account.old_tickets_archived?)
          exception_ticket_count = 0
          config_data = Config.archival
          archive_period = (config_data&.config && config_data.config[:archive_ticket_after]) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD
          begin
            account.workspaces.each do |workspace|
              workspace.tickets.where(["id between #{args[:from_ticket_id]} and #{args[:to_ticket_id]}  and updated_at < '#{archive_period.months.ago}' and status = #{::Ticket::TicketField::TicketStatus::CLOSED} and deleted = false and spam = false"]).order(:updated_at).find_in_batches(batch_size: ticket_batch_size) do |tickets|
                tickets&.each do |ticket|
                  raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)

                  start_time = Time.now.utc
                  Rails.logger.info "Archival started : account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{start_time}"

                  break if $redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1)
                  next if ticket.major_incident?

                  archived_ticket = Archive::TicketWorker.new.perform({ticket_id: ticket.id})
                  if archived_ticket.nil? || !archived_ticket
                    exception_ticket_count += 1
                  else
                    last_archive_ticket_id_of_job = ticket.id
                    processed_ticket_count += 1
                  end

                  end_time = Time.now.utc
                  Rails.logger.info "Archival finished: account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{Time.zone.now}, benchmark_time=#{end_time - start_time}"

                  break if exception_ticket_count >= max_exception_threshold
                end

                break if $redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1)
                send_email(account.id) && break if exception_ticket_count >= max_exception_threshold
                sleep_val = (BaseRedis.get_key(Redis::RedisKeys::STOP_LEGO_SYNC_REDIS_FLAG).presence || SLEEP).to_i
                sleep(sleep_val) if sleep_val > 0
                @break_script_execution = true if sleep_val.to_i == -1

                if processed_ticket_count >= max_tickets_per_job
                  enqueue_next_archival_job = true
                  current_account_id = account.id
                  @break_script_execution = true
                end
                break if @break_script_execution
              end
              break if $redis_others.get(stop_execution_key(args[:script_no])).to_i.eql?(-1)
              break if exception_ticket_count >= max_exception_threshold
              break if @break_script_execution
            end
          rescue => e
            Rails.logger.error "Exception on Ticket archival :: Shard Name - #{shard_name} Account ID - #{account.id} :: Exception Message - #{e.message}"
            NewRelic::Agent.notice_error(e, description: "Exception on Ticket archival :: Shard Name - #{shard_name} Account ID - #{account.id} :: Exception Message - #{e.message}")
          end
          if enqueue_next_archival_job
            job_id = Ticket::LisaArchiveMigrationJob.new.perform({shard_name: shard_name, script_no: args[:script_no], current_account_id: current_account_id, is_from_migration: is_from_migration, from_ticket_id: last_archive_ticket_id_of_job, to_ticket_id: args[:to_ticket_id]})
            Rails.logger.info(" enqueue job - #{last_archive_ticket_id_of_job} ----- #{args[:to_ticket_id]} --- Script No -- #{args[:script_no]} --  JOB ID - #{job_id}")
          end
        rescue Exception => e
          NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping ticket archival for Shard - #{shard_name} due to db replication lag") if e.is_a?(InfraAlertProcessor::DbBottleneckError)
        end
      end
    end

  private

    def max_tickets_per_job
      @max_tickets_per_job ||= (BaseRedis.get_key(Redis::RedisKeys::MAX_TICKETS_PER_JOB)&.to_i || MAX_TICKETS_PER_JOB)
    end

    def max_exception_threshold
      @max_exception_threshold ||= (BaseRedis.get_key(Redis::RedisKeys::MAX_EXCEPTION_THRESHOLD)&.to_i || MAX_EXCEPTION_THRESHOLD)
    end

    def ticket_batch_size
      @ticket_batch_size ||= (BaseRedis.get_key(Redis::RedisKeys::RECORD_BATCH_SIZE)&.to_i || RECORD_BATCH_SIZE)
    end

    def stop_execution_key(script_num)
      STOP_EXECUTION_KEY % { script_no: script_num }
    end

    def cc_mails
      all_cc_entries = ['amala.ray@freshworks.com', 'himanshu.negi@freshworks.com']
      cc_mails = BaseRedis.get_key(Redis::RedisKeys::ARCHIVE_CC_MAILS)
      all_cc_entries = all_cc_entries | JSON.parse(cc_mails) if cc_mails
      @cc_mails ||= all_cc_entries
    end

    def send_email(problematic_account_id)
      subject = 'Ticket archival: exception threshold is reached '
      content = "archiving tickets for account got failed: #{problematic_account_id}, pod: #{PodConfig['CURRENT_POD']}"
      CustomMailer.post(to: 'venkataramanjaneyulu.evana@freshworks.com', cc: cc_mails, subject: subject, content: content).deliver_custom
    end
  end
end