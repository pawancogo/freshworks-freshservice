# frozen_string_literal: true

class DetachGroupAndAgent < BaseWorker
  sidekiq_options queue: :scripts, retry: 1

  def perform(args)
    set_current_user args
    nullify_agent_on_unresolved_items(args[:group_id], args[:user_id]) if args[:group_id].present? && args[:user_id].present?
  end

  private

  def nullify_agent_on_unresolved_items(group_id, user_id)
    current_account = Account.current
    current_account.tickets.unresolved.where(group_id: group_id, responder_id: user_id).find_each(batch_size: 100) do |ticket|
      ticket.update(responder_id: nil)
    end
    # Not added feature check for modules itil & project before removing the data because if feature is removed data will be retained for 30 days.
    %w(problems itil_changes releases).each do |module_name|
      current_account.send(module_name).unresolved.where(group_id: group_id, owner_id: user_id).find_each(batch_size: 100) do |item|
        item.update(owner_id: nil)
      end
    end
    current_account.itil_tasks.non_completed_tasks.where(group_id: group_id, owner_id: user_id).or(current_account.itil_tasks.non_completed_tasks.where(parent_group_id: group_id, parent_owner_id: user_id)).find_each(batch_size: 100) do |task|
      task.update(owner_id: nil) if task.group_id.eql?(group_id) && task.owner_id.eql?(user_id)
      task.update(parent_owner_id: nil) if task.parent_group_id.eql?(group_id) && task.parent_owner_id.eql?(user_id)
    end
  end
end
