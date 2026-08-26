# frozen_string_literal: true
class Current
  module MigrationQueue
    extend self
    def enable_migration_queue!
      RequestStore[:migration_queue] = true
    end

    def migration_queue_enabled?
      !!RequestStore[:migration_queue]
    end

    def enable_adhoc_downstream!
      RequestStore[:adhoc_downstream] = true
    end

    def adhoc_downstream_enabled?
      !!RequestStore[:adhoc_downstream]
    end

    def enable_discovery_downstream!
      RequestStore[:discovery_downstream] = true
    end

    def discovery_downstream_enabled?
      !!RequestStore[:discovery_downstream]
    end

    def enable_supreme_console_worker!
      RequestStore[:supreme_console_worker] = true
    end

    def enable_supreme_console_read_only_worker!
      RequestStore[:supreme_console_read_only_worker] = true
    end

    def supreme_console_worker_enabled?
      !!RequestStore[:supreme_console_worker]
    end

    def supreme_console_read_only_worker_enabled?
      !!RequestStore[:supreme_console_read_only_worker]
    end
  end
end
