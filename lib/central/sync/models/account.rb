# frozen_string_literal: true

class Central::Sync::Models::Account < Central::Sync::Models::Base
  private

  # Note: We are returning total_records as 1 here because we are allowing only single account(Account.current) in resync flow
  def total_records(max_batch_limit)
    1
  end

  def process_records(max_batch_limit)
    status = Central::SyncStatus.fetch(job_id)
    @central_push && Account.current.send(:push_to_central_v2, Account.current.collect_properties_v2(central_options))
    @sqs_push && push_to_sqs(entity)
    status&.update_progress(last_model_id: Account.current.id, records_processed: 1)
    status&.complete
  end
end
