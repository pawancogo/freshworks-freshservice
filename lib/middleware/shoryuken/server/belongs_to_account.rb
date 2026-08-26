# frozen_string_literal: true

module Middleware
  module Shoryuken
    module Server
      class BelongsToAccount
        def initialize(options = {})
          @ignore = options.fetch(:ignore, [])
        end

        def call(worker_instance, queue, sqs_msg, body)
          if skip_account_middleware?(worker_instance)
            yield
          else
            msg = JSON.parse body
            Rails.logger.tagged(log_tags(msg, sqs_msg)) do
              account_id = msg['account_id'] || msg['args'].first['account_id']
              account_id = nil if msg['args'].first['skip_shard']
              portal_id = msg['portal_id']
              ::Current.original_user = msg['args'].first['original_user_id'] if msg['args'].first['original_user_id']
              ::Account.reset_current_account
              ::ActsAsTenant.current_tenant = nil
              if account_id
                Sharding.select_shard_of(account_id) do
                  account = ::Account.find(account_id)
                  account.make_current
                  ::ActsAsTenant.current_tenant = account
                  portal = account.portals.find_by(id: portal_id)
                  portal&.make_current
                  ::TimeZone.set_time_zone
                  yield
                end
              else
                yield
              end
            end
          end
        rescue DomainNotReady => e
          Rails.logger.error("Just ignoring the DomainNotReady Exception :: #{e.message}")
        end

        def log_tags(msg, sqs_msg)
          begin
            tags = []
            tags = (msg.try(:[], 'jid') || [])
            tags = sqs_msg.message_id.delete('-') if tags.blank? && sqs_msg.message_id.present?
          rescue
            tags = []
          end
          tags
        end

        def skip_account_middleware?(worker_instance)
          @ignore.include?(worker_instance.class.name)
        end
      end
    end
  end
end
