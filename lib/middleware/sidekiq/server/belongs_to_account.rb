module Middleware
  module Sidekiq
    module Server
      class BelongsToAccount
        def call(worker, msg, queue)
          account_id = msg["account_id"] || msg["args"].first[:account_id]
          account_id = nil if msg["args"].first[:skip_shard]
          portal_id = msg["portal_id"]
          ::Current.original_user = msg["args"].first[:original_user_id] if msg["args"].first[:original_user_id]
          unless account_id
            yield #might return nil
            return
          end
          ::Account.reset_current_account
          ActsAsTenant.current_tenant = nil

          Sharding.select_shard_of(account_id) do
            account = ::Account.fetch_by_id(account_id)
            account.make_current
            ActsAsTenant.current_tenant = account
            portal = account.portals.find_by(id: portal_id)
            portal&.make_current
            ::TimeZone.set_time_zone
            
            # Check for bg blacklisted queues
            begin
              queue_name_for_process = msg['ori_que'] ? msg['ori_que'] : msg['queue']
              return if SidekiqBlacklist.enabled?(msg)
              if SidekiqBlacklist.shoryuken_enabled?(msg['ori_que'], msg['queue'])
                Rails.logger.info "Pushing Sidekiq Jobs to SQS - wkr: #{msg['class']}, jid: #{msg['jid']}"
                ::Shoryuken::LoadBalancedWorker.enqueue(msg)
                return
              end
              if SidekiqBlacklist.slow_queue?(queue, queue_name_for_process)
                SidekiqBlacklist.add_to_slow_queue(msg, worker, queue_name_for_process)
                return
              end
            rescue => e
              Rails.logger.error("Error while fetching blacklist / slow queue - #{e.message} for account #{account.id} Backtrace => #{e.backtrace}")
            end
            yield
          end
        end
      end
    end
  end
end