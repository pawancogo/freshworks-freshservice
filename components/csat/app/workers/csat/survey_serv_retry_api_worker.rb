# frozen_string_literal: true

module Csat
  class SurveyServRetryApiWorker < BaseWorker
    include SurveyServHelper
    sidekiq_options queue: :survey_sync

    def perform(args)
      args.deep_symbolize_keys!
      retry_count = args[:retry_count].to_i
      log_with_tags("SurveyServRetryApiWorker :: Processing retry attempt #{retry_count} for account :: #{Account.current.id} :: args: #{args}")
      response = make_client_request_worker(body: args[:body],
        config_endpoint_key: args[:config_endpoint_key],
        method: args[:method],
        payload: args[:payload],
        params: args[:params],
        placeholder_url_params: args[:placeholder_url_params],
        headers: args[:headers],
        multipart: args[:multipart],
        retry_count: retry_count + 1
      )
      log_with_tags("acc:#{Account.current.id}, status: #{response.status}, body:#{response.body}, args: #{args}") if response.status.between?(400, 499)
    end
  end
end
