# frozen_string_literal: true
module Archive
  class TicketWorker

    def perform(args)
      @account = Account.current
      @args = HashWithIndifferentAccess.new(args)
      return unless valid_archive_request?(@args[:ticket_id])

      Sharding.run_on_primary do
        create_archive_ticket_with_body
        update_archived_flag
        stop_ticket_timesheet_timers
        modify_ticket_associations
        handle_platform_dependency
        delete_ticket_with_dependencies
      end
      @archive_ticket
    rescue Exception => e
      Rails.logger.info("Error while archiving ticket :: #{e.message} :: #{@args.inspect} :: #{e.backtrace}")
      false
    end

    private

    def valid_archive_request?(ticket_id)
      return if !@account.ticket_archival?
      @ticket = @account.tickets.find_by(id: ticket_id)
      # Though we have same check in ArchiveTicketJobs, we add this here as extra caution (in order to avoid archival if this fis invoked in other places)
      # This is temporary change. We will remove this once we started supporting archival of major incident.
      return if @ticket.major_incident?
      config_data = Config.archival
      @archive_period = (config_data && config_data.config && config_data.config[:archive_ticket_after]) || ::Archival::ArchivalConstants::DEFAULT_ARCHIVE_PERIOD
      @ticket && @ticket.closed? && (@ticket.updated_at < @archive_period.months.ago)
    end

    def create_archive_ticket_with_body
      @archive_core_base = Archive::Core::Ticket.new
      @archive_ticket = @archive_core_base.create_archive_ticket(@ticket)
    end

    def modify_ticket_associations
      return unless @archive_ticket && @archive_ticket.errors.messages.empty?
      # && @archive_ticket.progress -> Need to check if archive ticket in progress
      @archive_core_base.modify_archive_entity_association(@ticket)
    end

    def update_archived_flag
      return unless @archive_ticket && @archive_ticket.errors.messages.empty?
      @archive_core_base.update_archived_flag_for_related_tables(@ticket)
    end

    def delete_ticket_with_dependencies
      return unless @archive_ticket && @archive_ticket.errors.messages.empty?
      @archive_core_base.delete_entity_from_fs(@ticket)
    end

    def stop_ticket_timesheet_timers
      return unless @archive_ticket && @archive_ticket.errors.messages.empty?
      @ticket.tt_handle_stop_time_entry_timers and return if Account.current.advanced_time_tracking?
      @ticket.running_time_sheets.each do |timer|
        timer.stop_timer
        # Need to DO if required - sync time entry changes with integration apps
        # Integrations::TimeSheetsSync.update(timer, @account.system_user_from_cache)
      end
    end

    def handle_platform_dependency
      return unless @archive_ticket && @archive_ticket.errors.messages.empty?
      if dependency_worker_enabled?
        Rails.logger.info 'TicketWorker.handle_platform_dependency :: using UpdateArchiveTicketDependencies Worker'
        SidekiqWorker.enqueue(Ticket::UpdateArchiveTicketDependencies, {ticket_id: @ticket.display_id})
      else
        handle_platform_dependencies_inline
      end
    end

    def handle_platform_dependencies_inline
      archived_entry = Account.current.archived_tickets.find_by(ticket_id: @args[:ticket_id])
      archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(@ticket.display_id, archived_entry, @archive_ticket)
      Rails.logger.info 'TicketWorker.handle_platform_dependency :: using Inline Code'
      if archived_ticket
        push_payloads_downstream(archived_entry, archived_ticket)
      else
        Rails.logger.error "Error loading archivedTicket associations: ticket_id: #{@args[:ticket_id]}, account_id : #{Account.current.id}"
        Rails.logger.error "CentralPush, UpdateEsIndex Skipped associations: ticket_id: #{@args[:ticket_id]}, account_id : #{Account.current.id}"
      end
    end

    def push_payloads_downstream(archived_entry, archived_ticket)
      archived_ticket.generate_event_id
      # Handling archived_ticket_create
      archived_ticket.update_archived_es_index
      archived_ticket.push_archival_central_payload
      # Handling archived_ticket_create dependencies -> archived_note_create and archived_requested_item_create payload
      archived_ticket.update_archived_dependencies(stagger_payloads: @args[:stagger_downstream_payloads])
      archived_entry.generate_event_id
      # Handling ticket_archived search payload
      archived_entry.remove_es_document
      # not sending destroy for dependencies, since the rpm would breach during ticket archival migration,
      # TODO: Uncomment the below line after TicketArchivalMigration. Tracked Here: FS-199331
      archived_entry.push_archived_dependencies
      # Handling ticket_archived central payload
      archived_entry.push_ticket_archived_central_payload
    end

    def dependency_worker_enabled?
      MemoizeUntil.min(:enable_dependency_worker) do
        BaseRedis.key_exists?(Redis::RedisKeys::ENABLE_DEPENDENCY_WORKER)
      end
    end
  end
end
