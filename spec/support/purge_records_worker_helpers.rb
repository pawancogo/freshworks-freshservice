# frozen_string_literal: true

# Helpers for spec/workers/purge_records_worker_spec.rb (MigrationTemplates + drain).
module PurgeRecordsWorkerHelpers
  def process_itil_tasks_purge(model_config: nil, **job_args)
    mc = model_config || @model_config
    MigrationTemplates.process(
      'job_for_all_shards',
      {
        klass: 'PurgeRecordsWorker',
        model: 'itil_tasks',
        model_config: mc,
        set_queue: :purge_tasks,
        retry: 0,
        raise_exception: true
      }.merge(job_args)
    )
    RunMigrationTemplate.drain
  end
end
