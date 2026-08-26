# frozen_string_literal: true
module Asset
  class BulkUpdateApplication < BaseWorker
    sidekiq_options queue: :random_jobs

    def perform(args)
      return unless args[:condition] && args[:attributes]
      Account.current.cmdb_applications
      .joins(args[:join_assoc].to_sym).where(args[:condition])
      .update_all_in_batches(args[:attributes], nil, {exec_method_name: {send_to_esv2_and_central: nil}})
    end
  end
end
