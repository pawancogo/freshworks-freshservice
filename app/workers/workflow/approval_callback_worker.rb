# frozen_string_literal: true

module Workflow
  class ApprovalCallbackWorker < BaseWorker
    sidekiq_options queue: :workflow, retry: 0

    def perform(args)
      data_param = fetch_params(args[:file_key])
      Rails.logger.info "[APPROVAL_CALLBACK][DATA_PARAMS] #{data_param}"
      Workflow::Callback::Executor::ApprovalCallbackExecutor.new(data_param.deep_symbolize_keys).resume_execution
    end

    private

    def fetch_params(file_key)
      JSON.load(CloudAdapter::Storage.read(file_key, S3_CONFIG[:bucket]))
    end
  end
end
