# frozen_string_literal: true
# To Reset api v1 limit to 1000
class ResetApiLimit < BaseWorker
  sidekiq_options queue: :random_jobs, retry: 3

  def perform(args)
    Account.current.account_additional_settings_from_cache.update_attribute(:api_limit, Helpdesk::ApiMethods::API_LIMIT)
    Account.current.clear_api_limit_cache
  end
end
