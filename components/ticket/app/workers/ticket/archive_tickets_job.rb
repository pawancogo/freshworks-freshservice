# frozen_string_literal: true
include Archival::ArchivalConstants
class Ticket::ArchiveTicketsJob < MigrationTemplates::TenantJobExecutor
  MAX_TICKETS_PER_JOB = 50000
  MAX_EXCEPTION_THRESHOLD = 100
  RECORD_BATCH_SIZE = 500
  SLEEP = 3

  class << self
    def conditions_for_tenant_scoper(args)
      current_account_id = args[:meta_args][:current_account_id] || 0
      {conditions: "id >= #{current_account_id}"}
    end

    def process_per_tenant(account, args)
      begin
        is_from_migration = args[:is_from_migration]
        processed_ticket_count = 0

        if !(account.ticket_archival? && account.old_tickets_archived?) && !BaseRedis.sismember?(Redis::RedisKeys::KAIROS_SKIP_LIST, account.id) && tickets_more_than_threshold_count?(account)
          account.enable_ticket_archival!
          account.enable_old_tickets_archived!
        end

        if account.ticket_archival? && (is_from_migration || account.old_tickets_archived?)
          exception_ticket_count = 0
          config_data = Config.archival
          archive_period = (config_data&.config && config_data.config[:archive_ticket_after]) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD
          begin
            account.tickets.where(["updated_at < '#{archive_period.months.ago}' and status = #{::Ticket::TicketField::TicketStatus::CLOSED} and deleted = false and spam = false"]).order(:updated_at).find_in_batches(batch_size: ticket_batch_size) do |tickets|
              raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(args[:shard_name])
              tickets.each do |ticket|
                start_time = Time.now.utc
                Rails.logger.info "Archival started : account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{start_time}"
                # We don't want to archive major incident tickets. So, we are skipping those tickets.
                # This is temporary change. We will remove this once we started supporting archival of major incident.
                next if ticket.major_incident?
                processed_ticket_count += 1
                archived_ticket = Archive::TicketWorker.new.perform({ticket_id: ticket.id})
                exception_ticket_count += 1 if archived_ticket.nil? || !archived_ticket
                break if exception_ticket_count >= max_exception_threshold
                end_time = Time.now.utc
                Rails.logger.info "Archival finished: account_id : #{account.id}, ticket_id : #{ticket.id}, time : #{Time.zone.now}, benchmark_time=#{end_time - start_time}"
              end

              # setting KAIROS_LAST_PROCESSED with a 1 hour timeout, so that if another job is enqueued, it can be skipped running
              BaseRedis.set_key_with_expiry(Redis::RedisKeys::KAIROS_LAST_PROCESSED, 3600, tickets.last.id)

              send_email(account.id) && break if exception_ticket_count >= max_exception_threshold
              sleep_val = (BaseRedis.get_key(Redis::RedisKeys::STOP_LEGO_SYNC_REDIS_FLAG).presence || SLEEP).to_i
              sleep(sleep_val) if sleep_val > 0
              if processed_ticket_count >= max_tickets_per_job || sleep_val.to_i == -1
                args[:meta_args][:enqueue_next_job] = (sleep_val.to_i == -1) ? false : true
                args[:meta_args][:current_account_id] = account.id
                args[:meta_args][:break_tenant_loop] = true
                break
              end
            end
          rescue => e
            Rails.logger.info "Exception on Ticket archival :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Exception Message - #{e.message}"
            NewRelic::Agent.notice_error(e, description: "Exception on Ticket archival :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Exception Message - #{e.message}")
          end
        end
        Current.clear_configs_for(:archival)
      rescue Exception => e
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping ticket archival for Shard - #{args[:shard_name]} due to db bottleneck") if e.is_a?(InfraAlertProcessor::DbBottleneckError)
      end
      args
    end

    private

    def max_tickets_per_job
      MemoizeUntil.hour(:archive_tickets_max_tickets_per_job) { (BaseRedis.get_key(Redis::RedisKeys::MAX_TICKETS_PER_JOB)&.to_i || MAX_TICKETS_PER_JOB) }
    end

    def max_exception_threshold
      MemoizeUntil.hour(:archive_tickets_max_exception_threshold) { (BaseRedis.get_key(Redis::RedisKeys::MAX_EXCEPTION_THRESHOLD)&.to_i || MAX_EXCEPTION_THRESHOLD) }
    end

    def ticket_batch_size
      MemoizeUntil.hour(:archive_tickets_ticket_batch_size) { (BaseRedis.get_key(Redis::RedisKeys::RECORD_BATCH_SIZE)&.to_i || RECORD_BATCH_SIZE) }
    end

    def kairos_archival_ticket_threshold
      MemoizeUntil.day(:kairos_archival_ticket_threshold) { BaseRedis.get_key(Redis::RedisKeys::KAIROS_ARCHIVAL_TICKET_THRESHOLD)&.to_i || 500000 }
    end

    def tickets_more_than_threshold_count?(account)
      has_more = false
      begin
        tkt_count = 0
        account.workspaces.each do |workspace|
          tkt_count += workspace.tickets.where('deleted = false and spam = false').count
        end
        has_more = true if tkt_count >= kairos_archival_ticket_threshold
      rescue => e
        Rails.logger.error("Ticket::ArchiveTicketsJob exception: #{e.message} trace: #{e.backtrace}")
        has_more = true if e.message.include?('maximum statement execution time exceeded')
      end
      has_more
    end

    def cc_mails
      all_cc_entries = ['amala.ray@freshworks.com']
      cc_mails = BaseRedis.get_key(Redis::RedisKeys::ARCHIVE_CC_MAILS)
      all_cc_entries = all_cc_entries | JSON.parse(cc_mails) if cc_mails
      MemoizeUntil.hour(:archive_tickets_cc_mails) { all_cc_entries }
    end

    def send_email(problematic_account_id)
      subject = 'Ticket archival: exception threshold is reached '
      content = "archiving tickets for account got failed: #{problematic_account_id}, pod: #{PodConfig['CURRENT_POD']}"
      CustomMailer.post(to: 'sumanth.thatipelly@freshworks.com', cc: cc_mails, subject: subject, content: content).deliver_custom
    end
  end
end
