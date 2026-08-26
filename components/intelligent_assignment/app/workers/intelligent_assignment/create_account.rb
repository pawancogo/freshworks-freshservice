# frozen_string_literal: true
# This worker is used to create an account in the RouteIq service

module IntelligentAssignment
  class CreateAccount < BaseWorker
    sidekiq_options queue: :route_iq, retry: 3

    def perform(args)
      begin
        # Call the RouteIq account service create API
        IntelligentAssignment::RouteIq::AccountService.call(operation: 'create', payload: account_create_payload, options: args[:options])
        enqueue_migration_worker if args[:migrate_data]
      rescue => e
        IntelligentAssignment::Logger.log_error(exception: e, current_account_id: Account.current.id)
        raise e
      end
    end

    private

    def enqueue_migration_worker
      SidekiqWorker.enqueue(IntelligentAssignment::AccountDataMigrationWorker, {})
    end

    def account_create_payload
      {
        product_id: AppConfig['app_name'].downcase,
        account_id: account.id,
        domain_name: account.full_domain
      }
    end

    def account
      Account.current
    end
  end
end
