# frozen_string_literal: true
module IntelligentAssignment
  module Public
    # Just a public wrapper for the AccountService
    class AccountService
      class << self
        def execute(args)
          case args[:operation]
          when 'create'
            enqueue_create_job(migrate_data: args[:migrate_data])
          when 'update', 'delete', 'get'
            enqueue_job(operation: args[:operation], payload: args[:payload] || {})
          else
            raise ArgumentError, "Unknown operation: #{args[:operation]}"
          end
        end

        private

        def enqueue_job(operation: 'update', payload: {})
          worker_type_class = operation.eql?('delete') ? GlobalSidekiqWorker : SidekiqWorker
          worker_type_class.enqueue(
            IntelligentAssignment::ManageAccount, { operation: operation, payload: payload, options: account_params }
          )
        end

        def enqueue_create_job(migrate_data: false)
          SidekiqWorker.enqueue(IntelligentAssignment::CreateAccount, { options: account_params, migrate_data: migrate_data })
        end

        def account_params
          {
            account_id: Account.current.id,
            account_domain: Account.current.full_domain,
            user_id: account_manager.id,
            user_privileges: IntelligentAssignment::Privileges.for(account_manager)
          }
        end

        def account_manager
          @account_manager ||= Account.current.account_managers.last
        end
      end
    end
  end
end
