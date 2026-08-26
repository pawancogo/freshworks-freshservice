# frozen_string_literal: true
class PurgeOldHelpdeskActivities < MigrationTemplates::TenantJobExecutor
  RETAIN_COUNT = 1000
  MODULES_TO_BE_PURGED = ['Helpdesk::Ticket', 'Itil::Change'].freeze

  extend FreshdeskCore::Model

  class << self
    # rubocop:disable Metrics/AbcSize
    def conditions_for_tenant_scoper(args)
      time_zones = Timezone::Constants::UTC[args[:current_hour].to_s]
      scoping_conditions = {joins: :subscription}
      conditions_string = ""
      values = []
      if time_zones.present?
        conditions_string += "time_zone IN (?)"
        values << time_zones
      end
      conditions_string += " AND " if conditions_string.present?
      conditions_string += "subscriptions.state != 'suspended'"
      if conditions_string.present?
        scoping_conditions[:conditions] = [conditions_string, *values]
      end
      scoping_conditions
    end

    def process_per_tenant(account, args)
      begin
        Sharding.run_on_replica do
          last_activity_id = ActiveRecord::Base.connection.execute('select id from helpdesk_activities where account_id=%s ORDER BY id DESC LIMIT %s, 1' % [account.id, RETAIN_COUNT - 1]).first&.first
          next if last_activity_id.blank?
          account.activities.where('id < ? AND created_at < ?', last_activity_id, (Time.now - 30.days).utc).where(notable_type: MODULES_TO_BE_PURGED).select(:id).find_in_batches(batch_size: 500) do |activities|
            raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(args[:shard_name])
            activity_ids = activities.map(&:id)
            Sharding.run_on_primary do
              delete_batch(account.id, 'helpdesk_activities', activity_ids) if activity_ids.present?
            end
            sleep 3
          end
        end
      rescue Exception => e
        raise InfraAlertProcessor::DbBottleneckError if e.is_a?(InfraAlertProcessor::DbBottleneckError)
        NewRelic::Agent.notice_error(e, { description: "Error while purging activities - #{e.message}" })
      rescue InfraAlertProcessor::DbBottleneckError
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping activities purge for Shard - #{args[:shard_name]} due to db bottleneck")
      end
      args
    end
    # rubocop:enable Metrics/AbcSize
  end
end
