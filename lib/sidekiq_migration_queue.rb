# frozen_string_literal: true
module SidekiqMigrationQueue
  extend self

  MIGRATION_QUEUE = 'migration_queue'
  SKIP_QUEUES = %w(import_queue import_attachment import_status)
  ADHOC_MIG_QUEUE = "adhoc_backend_migration"
  ADHOC_DWNSTRM_QUEUE = 'adhoc_mig_downstream'
  DISCOVERY_DWNSTRM_QUEUE = 'disc_downstream'
  RUN_HEAVY_MIGRATION_CLASS = 'Scripts::RunHeavyMigrations'
  LHM_MIG_QUEUE = "lhm_migration"
  RUN_LHM_MIGRATION_CLASS = 'Scripts::RunLhmMigrations'
  SUPREMEONE_QUEUE = 'supremeone'
  SUPREMEONE_READ_ONLY_QUEUE = 'supremeone_read_only'
  SUPREMEONE_DWNSTRM_QUEUE = 'supremeone_downstream'
  DISCOVERY_QUEUES = %w(heavyjob_agent heavyjob_saas)

  def route_to_migration_queue(msg)
    return if SKIP_QUEUES.include?(msg['queue'])
    msg['ori_que'] = msg['queue'] unless msg['ori_que'] # copying that original queue name
    msg['queue'] = MIGRATION_QUEUE
  end

  def route_to_adhoc_downstream(msg)
    msg['queue'] = ADHOC_DWNSTRM_QUEUE
  end

  def route_to_discovery_downstream(msg)
    msg['queue'] = DISCOVERY_DWNSTRM_QUEUE
  end

  def migration_queue?(queue_name)
    queue_name == MIGRATION_QUEUE
  end

  def adhoc_downstream?(queue)
    queue.eql?(ADHOC_MIG_QUEUE) || queue.eql?(ADHOC_DWNSTRM_QUEUE)
  end

  def route_to_supremeone_downstream(msg)
    msg['queue'] = SUPREMEONE_DWNSTRM_QUEUE
  end

  def route_to_supremeone_read_only(msg)
    msg['queue'] = SUPREMEONE_READ_ONLY_QUEUE
  end

  def supreme_console_worker?(queue)
    SUPREMEONE_QUEUE.eql?(queue) || SUPREMEONE_DWNSTRM_QUEUE.eql?(queue)
  end

  def supreme_console_read_only_worker?(queue)
    SUPREMEONE_READ_ONLY_QUEUE.eql?(queue)
  end

  def discovery_sidekiq_worker?(queue)
    DISCOVERY_QUEUES.include?(queue)
  end

  def discovery_downstream_worker?(queue)
    queue.eql?(DISCOVERY_DWNSTRM_QUEUE)
  end
end
