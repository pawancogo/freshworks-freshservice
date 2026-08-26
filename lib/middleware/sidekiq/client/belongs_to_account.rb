module Middleware
  module Sidekiq
    module Client
      class BelongsToAccount

        def call(worker, msg, queue,redis_pool)
          # Sidekiq grouped queue changes, enqueue to new group queue if exist, else enqueue to queue from args
          msg['ori_que'] = queue unless msg['ori_que']
          msg["queue"] = SIDEKIQ_CLASSIFICATION_MAPPING.key?(queue) ? SIDEKIQ_CLASSIFICATION_MAPPING[queue] : queue

          # do not set account id again - retry/scheduled
          if msg["belongs_to_account"] && !msg["account_id"]
            msg["account_id"] = ::Account.current.id
          end
          # Handling partner migrations
          msg['partner_migration'] = ::Current::PartnerMigration.partner_migration_enabled?

          unless SidekiqBlacklist.global_or_tenant_slow_queue?(msg['ori_que'])
            # Move the job to adhoc_mig_downstream when the adhoc downstream enabled, which will be enabled for jobs running from adhoc migration queue
            # Move the job to migration queue when the migration queue enabled which can be enabled at job level on need basis
            # Dont Change the order of the conditions as it will affect the routing of the jobs
            if ::Current::MigrationQueue.supreme_console_read_only_worker_enabled?
              ::SidekiqMigrationQueue.route_to_supremeone_read_only(msg)
            elsif ::Current::MigrationQueue.adhoc_downstream_enabled?
              ::SidekiqMigrationQueue.route_to_adhoc_downstream(msg)
            elsif ::Current::MigrationQueue.discovery_downstream_enabled?
              ::SidekiqMigrationQueue.route_to_discovery_downstream(msg)
            elsif ::Current::MigrationQueue.migration_queue_enabled?
              ::SidekiqMigrationQueue.route_to_migration_queue(msg)
            elsif ::Current::MigrationQueue.supreme_console_worker_enabled? && !SidekiqMigrationQueue.adhoc_downstream?(msg["queue"])
              ::SidekiqMigrationQueue.route_to_supremeone_downstream(msg)
            end

          end
          # Check for bg blacklisted queues
          return if ::SidekiqBlacklist.enabled?(msg)
          yield
        end

      end
    end
  end
end
