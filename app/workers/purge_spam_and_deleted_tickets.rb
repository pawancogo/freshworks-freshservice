# frozen_string_literal: true

class PurgeSpamAndDeletedTickets < MigrationTemplates::TenantJobExecutor
  TICKET_ASSOCIATIONS = %w(notes attachments all_itil_tasks activities)

  class << self
    def pre_process(args)
      args.tap do |hsh|
        hsh[:date] = (Date.today - 6.months).to_s
        hsh[:purge_closed_ticket_accounts] = BaseRedis.smembers(Redis::RedisKeys::PURGE_CLOSED_TICKET_ACCOUNT_IDS).map(&:to_i)
     end
    end

    def conditions_for_tenant_scoper(args)
      skip_purge_accounts = BaseRedis.smembers(Redis::RedisKeys::SKIP_PURGE_ACCOUNT_IDS)
      skip_purge_accounts = '' if skip_purge_accounts.empty?
      time_zones = Timezone::Constants::UTC[args[:current_hour].to_s]
      conditions_string = ""
      values = []
      if time_zones.present?
        conditions_string += "time_zone IN (?)"
        values << time_zones
      end
      if skip_purge_accounts.present?
        conditions_string += " AND " if conditions_string.present?
        conditions_string += "id NOT IN (?)"
        values << skip_purge_accounts
      end
      conditions_string.present? ? { conditions: [conditions_string, *values] } : {}
    end

    def process_per_tenant(account, args)
      begin
        purge_condition = (args[:purge_closed_ticket_accounts].include?(account.id) ? ["(spam=true OR deleted=true OR status = ?) AND updated_at < (?)", ::Ticket::TicketField::TicketStatus::CLOSED, args[:date]] : ["(spam=true OR deleted=true) AND updated_at < (?)", args[:date]])
        account.tickets.where(purge_condition).find_in_batches(batch_size: 50) do |tickets|
          raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(args[:shard_name])
          tickets.each do |ticket|
            begin
              TICKET_ASSOCIATIONS.each do |association|
                ticket.send(association).find_each(batch_size: 50) do |association_object|
                    association_object.bulk_purge = true if association.eql?('attachments')
                    association_object.destroy
                end
              end
              ticket.destroy
              Rails.logger.info "Failed to Destroy Ticket :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Ticket ID - #{ticket.id}" unless ticket.destroyed?
            rescue => e
              Rails.logger.info "Exception on Ticket Purge :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Ticket ID - #{ticket.id} :: Exception Message - #{e.message}"
              NewRelic::Agent.notice_error(e, description: "Exception on Ticket Purge :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Ticket ID - #{ticket.id} :: Exception Message - #{e.message}")
            end
          end
          sleep(3)
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping ticket purge for Shard - #{args[:shard_name]} due to db replication lag") if e.is_a?(InfraAlertProcessor::DbBottleneckError)
      end
      args
    end
  end
end
