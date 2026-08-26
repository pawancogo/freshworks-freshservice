# frozen_string_literal: true
class Cmdb::InactiveProbeSchedule < BaseWorker
  sidekiq_options queue: :inactive_probe_schedule

  def perform(args = {})
    args.symbolize_keys!
    Sharding.run_on_all_replicas do
      Account.select('accounts.id').joins(joins_query).where(conditions_query(args)).group('accounts.id').find_in_batches(batch_size: 300) do |accounts|
        accounts.each do |account|
          SidekiqWorker.enqueue(Cmdb::ProbeInactiveReport, { account_id: account.id })
        end
      end
    end
  end

  private

  def joins_query
    <<-QUERY.gsub(/\s+/, ' ')
      INNER JOIN features ON features.account_id = accounts.id AND features.type = 'CmdbFeature'
      INNER JOIN subscriptions ON subscriptions.account_id = accounts.id AND subscriptions.state != 'suspended'
      INNER JOIN itil_probes ON itil_probes.account_id = accounts.id
    QUERY
  end

  def conditions_query(args)
    conditions = ['itil_probes.status = (?) AND itil_probes.deleted = (?)', Itil::Probe::STATUS[:active], false]
    return conditions if args[:account_modulo].blank?
    conditions[0] += ' AND MOD(accounts.id, 4) = (?)'
    conditions << args[:account_modulo]
    conditions
  end
end
