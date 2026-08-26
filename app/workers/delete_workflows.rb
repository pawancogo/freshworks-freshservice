# frozen_string_literal: true
class DeleteWorkflows < BaseWorker
  sidekiq_options queue: :detach_workflow

  def perform(args)
    account = Account.current
    account.all_workflows.configitem_workflows.each { |workflow| workflow.destroy if(args[:subtree_ids].include?(workflow.additional_config[:asset_type_id])) }
  end
end
