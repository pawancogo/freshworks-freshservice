# frozen_string_literal: true
class BackToWork::DataDestroyWorker < BaseWorker
  sidekiq_options queue: :random_jobs, retry: 1

  def perform(args)
    destroy_data(args)
  end

  private

  def destroy_data(args)
    destroy_service_items(args[:service_item_ids])
    destroy_service_category(args[:service_category])
    destroy_workflows(args[:workflow])
  end

  def destroy_service_items(item_ids)
    items = Account.current.catalog_items.where(id: item_ids)
    items.each do|item|
      item.is_requested? ? item.update(deleted: true) : (item.catalog_item_fields.map(&:mark_for_destruction) and item.destroy)
    end
  end

  def destroy_service_category(category_ids)
    categories = Account.current.catalog_categories.where(id: category_ids)
    categories.each do|category|
      category.destroy
    end
  end

  def destroy_workflows(workflow_ids)
    ActsAsTenant.with_tenant(Account.current) do
      workflows = Account.current.workflows.where(id: workflow_ids)
      workflows.each do|workflow|
        SidekiqWorker.enqueue(DetachWorkflow, { event_ids: workflow.events.pluck(:id), account_id: Account.current.id, module_type: :ticket }) unless workflow.events.blank?
        child_workflow = wf_scoper.find_by(parent_id: workflow.id)
        child_workflow.update_attribute(:parent_id, nil) if child_workflow
        workflow.destroy
      end
    end
  end

  def wf_scoper
    Account.current.all_workflows.ticket_workflows.latest
  end
end
