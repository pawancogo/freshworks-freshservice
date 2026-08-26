# frozen_string_literal: true
module InstanceManagement
  class DetachedInstanceWorker < BaseWorker
    sidekiq_options queue: :im_instance_creation

    def perform(args)
      begin
        args.deep_symbolize_keys!
        Sharding.select_shard_of(args[:account_id]) do
          set_source_context(args)
          context = 'DetachCloneParentPopulation'

          MigrationService::Steps::OrganizeWs::ApiNamePopulator.try_enqueue_api_name_populator(Account.current, context, sync_population: true)

          # enqueue clone creation
          GlobalSidekiqWorker.enqueue(InstanceManagement::ClonedInstanceWorker, {
              account_id: args[:account_id],
              current_user_email: args[:current_user_email],
              instance_mapping_id: args[:instance_mapping_id],
              acts_as_tenant: args[:acts_as_tenant]
            })
        end
      rescue => e
        ::Utils::TaggedLogger.info("message = #{e.message}", 'Exception', 'PopulateApiName', 'Worker', nrel: 1)
        ::Utils::TaggedLogger.info("backtrace = #{e.backtrace}", 'Exception', 'PopulateApiName', 'Worker')
      end
    end

    private

    def set_source_context(args)
      Account.fetch_by_id(args[:account_id]).make_current
      Account.current.users.find_by(email: args[:current_user_email]).make_current
      ActsAsTenant.current_tenant = Account.current
    end
  end
end
