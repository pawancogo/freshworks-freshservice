# frozen_string_literal: true

module Channel
  module Workflow
    module Callback
      class ApprovalController < BaseController
        before_action :log_callback_info

        def handle_callback
          file_name = SecureRandom.uuid
          CloudAdapter::Storage.store(file_name, params['meta_info'].to_json, S3_CONFIG[:bucket])
          SidekiqWorker.enqueue(::Workflow::ApprovalCallbackWorker, { file_key: file_name, acts_as_tenant: true })
          render '/response', status: :accepted
        end

        private

        def log_callback_info
          Rails.logger.info "[APPROVAL_CALLBACK] callback for the request_id #{params.dig('meta_info', 'request_id')}"
        end

        def validate_idempotency
          idempotency_key = Redis::RedisKeys::WORKFLOW_CALLBACK_VALIDATOR % { account_id: Account.current.id, request_id: meta_data[:request_id] }
          duplicate_callback = get_others_redis_key(idempotency_key)
          if duplicate_callback
            Rails.logger.info "[APPROVAL_CALLBACK][DUPLICATE_CALLBACK] #{meta_data[:request_id]} #{Account.current.id}"
            render_request_error(:duplicate_callback, :conflict)
            return
          else
            set_others_redis_key(idempotency_key, true, 900)
          end
        end

        def allowed_permit_action?
          false
        end

        def meta_data
          @meta_data ||= params[cname][:meta_info]
        end
      end
    end
  end
end
