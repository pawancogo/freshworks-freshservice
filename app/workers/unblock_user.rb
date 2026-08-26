class UnblockUser < BaseWorker
  sidekiq_options queue: :scripts

  def perform(args)
    bulk_user_update_with_audit_logs(args[:user_id], {blocked: false, blocked_at: nil })
  end

  def bulk_user_update_with_audit_logs(user_ids, params_hash)
    Array(user_ids).each { |user_id| User.find(user_id)&.update_column_with_audit_logs(params_hash) }
  end
end