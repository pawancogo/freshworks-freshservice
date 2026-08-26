# frozen_string_literal: true

# Worker that handles retry logic for BulkImport::JobEnqueuer
# This worker is enqueued with a delay when the original enqueue fails,
# and it calls back to JobEnqueuer to retry the enqueue operation.
class BulkImportEnqueueRetryWorker < BaseWorker
  sidekiq_options queue: :fs_bulk_import, retry: 0

  # @param args [Hash] Arguments containing:
  #   - worker_class: String name of the worker class to enqueue
  #   - params: Hash or Array of params for single/bulk enqueue
  #   - retry_count: Integer current retry count
  #   - bulk: Boolean whether this is a bulk enqueue
  def perform(args)
    worker_class_name = args[:worker_class]
    params = args[:params]
    retry_count = args[:retry_count]
    bulk = args[:bulk]

    worker_class = worker_class_name.constantize

    if bulk
      # Inject retry count into first job's params (JobEnqueuer extracts it from there)
      params_with_retry = params.map.with_index do |p, i|
        i.zero? ? p.merge(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count) : p
      end
      ::BulkImport::JobEnqueuer.push_bulk(worker_class, params_with_retry)
    else
      params_with_retry = params.merge(::BulkImport::JobEnqueuer::RETRY_COUNT_KEY => retry_count)
      ::BulkImport::JobEnqueuer.enqueue(worker_class, params_with_retry)
    end
  rescue => e
    ::Rails.logger.error(
      'BulkImportEnqueueRetryWorker: Failed to retry enqueue - ' \
      "worker=#{worker_class_name} retry_count=#{retry_count} bulk=#{bulk} " \
      "error=#{e.class}: #{e.message}"
    )
    raise e
  end
end
