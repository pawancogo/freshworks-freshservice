module Middleware
  module Sidekiq
    module Client
      class BelongsToUser

        def call(worker, msg, queue,redis_pool)
          # do not set current user id again - retry/scheduled and payload is already pushed to S3
          msg["args"][0]["current_user_id"] = User.current.id if !msg["payload_id"] && !msg["args"][0]["current_user_id"] && User.current
          msg["args"][0][:original_user_id] = Current.original_user if Current.original_user
          yield
        end
      end
    end
  end
end
