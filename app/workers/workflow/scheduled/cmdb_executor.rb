# frozen_string_literal: true
class Workflow::Scheduled::CmdbExecutor < Workflow::Scheduled::BaseExecutor
  sidekiq_options queue: :scheduled_workflow_cmdb, retry: 0

  private

  def feature_enabled?(workflow)
    Account.current.features_included?(:cmdb)
  end

  def data_changed?(rec)
    return true if super(rec)
    return rec.level_field_attributes.present?
   end

  def evaluate_on_list(current_workspace, workflow, offset = 0, limit = MAX_LIMIT)
    if limit <= BATCH_SIZE
      assets_list(current_workspace, workflow, offset, limit).distinct
    else
      assets_list_all(current_workspace, workflow, offset).distinct
    end
  end

  def assets_list(current_workspace, workflow, offset, limit)
    ci_type_id = workflow.additional_config[:asset_type_id]
    return scoper(current_workspace, :config_items).active.order(created_at: :desc, id: :desc).offset(offset).limit(limit) if ci_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID
    scoper(current_workspace, :config_items).active.where(ci_type_id: fetch_ci_type_ids(ci_type_id)).order(created_at: :desc, id: :desc).offset(offset).limit(limit)
  end

  def assets_list_all(current_workspace, workflow, offset)
    ci_type_id = workflow.additional_config[:asset_type_id]
    return scoper(current_workspace, :config_items).active.order(created_at: :desc, id: :desc).offset(offset) if ci_type_id == Admin::WorkflowsHelper::ALL_ASSETS_ID
    scoper(current_workspace, :config_items).active.where(ci_type_id: fetch_ci_type_ids(ci_type_id)).order(created_at: :desc, id: :desc).offset(offset)
  end

  def table_name(module_id)
    'cmdb_config_items'
  end

  def fetch_ci_type_ids(ci_type_id)
    asset_type = Account.current.ci_types.find_by(id: ci_type_id)
    Account.current.ci_types.where(id: asset_type.subtree_ids).ids
  end
end
