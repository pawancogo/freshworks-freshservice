# frozen_string_literal: true

class DeleteRequesterGroupMapping < BaseWorker
  sidekiq_options queue: :scripts, retry: 1

  def perform(args)
    return unless Account&.current.present? && args[:group_id].present?
    set_current_user args
    Itil::RequesterGroupMapping.where('account_id = ? and group_id = ?', Account.current , args[:group_id]).find_each(batch_size: 1000) do |requester_group_mapping|
      requester_group_mapping.requester_group_id = args[:group_id]
      requester_group_mapping.requester_group_name = args[:group_name]
      requester_group_mapping.destroy
    end
  end
end
