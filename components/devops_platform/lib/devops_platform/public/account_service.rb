# frozen_string_literal: true
module DevopsPlatform
  module Public
    # Just a public wrapper for the AccountService
    class AccountService
      class << self
        def create
          enqueue_job('create', account_create_payload)
        end

        def update(payload = {})
          enqueue_job('update', payload)
        end

        def delete
          enqueue_job('delete')
        end

        private

        def enqueue_job(operation, payload = {})
          worker_type_class = (operation == 'delete') ? GlobalSidekiqWorker : SidekiqWorker
          worker_type_class.enqueue(
            DevopsPlatform::ManageAccount,
            {
              account_id: account.id,
              account_domain: account.full_domain,
              payload: payload,
              operation: operation
            }
          )
        end

        def account_create_payload
          {
            product_id: AppConfig['app_name'].downcase,
            product_account_id: account.id,
            product_domain: account.full_domain,
            status: account.subscription_from_cache.state,
            plan: account.subscription_from_cache.plan_name
          }
        end

        def account
          Account.current
        end
      end
    end
  end
end
