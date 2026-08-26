# frozen_string_literal: true
module Ticket
  module ExportCommonMethods
    private

    def update_ticket_export_batch_status(batch, status)
      Rails.logger.info "update_ticket_export_batch_status : #{batch}, #{status}"
      batch_key = batch_export_redis_key('TicketsBatchExport', batch)
      BaseRedis::SpamWatcher.add_to_hash_with_expiry(@data_export.ticket_export_batch_status_hash, batch_key, status)
    end

    def update_archived_ticket_export_batch_status(batch, status)
      Rails.logger.info "update_archived_ticket_export_batch_status : #{batch}, #{status}"
      batch_key = batch_export_redis_key('ArchivedTicketsBatchExport', batch)
      BaseRedis::SpamWatcher.add_to_hash(@data_export.archived_ticket_export_batch_status_hash, batch_key, status)
    end

    def update_archived_export_outer_batch_status(batch, status)
      Rails.logger.info "update_archived_ticket_export_outer_batch_status : #{batch}, #{status}"
      batch_key = batch_export_redis_key('ArchivedTicketsOuterBatchExport', batch)
      BaseRedis::SpamWatcher.add_to_hash(@data_export.archived_ticket_export_outer_batch_status_hash, batch_key, status)
    end

    def batch_export_redis_key(module_name, batch)
      "#{module_name}_#{batch}"
    end

    def set_current_user(user_id)
      user = Account.current.users.find(user_id)
      user.make_current
      TimeZone.set_time_zone
    end

    def get_archived_outer_batch_status_hash
      @data_export.archived_ticket_export_outer_batch_status_hash
    end

    def get_archived_inner_batch_status_hash
      @data_export.archived_ticket_export_batch_status_hash
    end

    def send_email_on_failure
      DataExportMailer.data_export_failure({
        from: Helpdesk::EMAIL[:from],
        subject: I18n.t('export_data.export_failure', domain: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('full_domain')),
        to: User.current.email,
        content: I18n.t('export_data.ticket_export.failure_error_presence')
        }).deliver_custom
    end
  end
end
