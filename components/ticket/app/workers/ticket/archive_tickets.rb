# frozen_string_literal: true
class Ticket::ArchiveTickets < BaseWorker

  sidekiq_options queue: :archive_tickets, retry: 0

  def perform(args)
    return if BaseRedis.get_key(Redis::RedisKeys::GLOBAL_FLAG_FOR_TICKET_ARCHIVAL).nil?
    if BaseRedis.key_exists?(Redis::RedisKeys::KAIROS_LAST_PROCESSED)
      Rails.logger.info 'Kairos Ticket::ArchiveTicketsJob already running, hence not enqueuing another one'
      return
    end
    MigrationTemplates.process('job_for_all_shards', {klass: 'Ticket::ArchiveTicketsJob', set_queue: :archive_tickets, retry: 3, raise_exception: true})
  end

end
