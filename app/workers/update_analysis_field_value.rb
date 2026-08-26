# frozen_string_literal: true
class UpdateAnalysisFieldValue < BaseWorker
  # Adding a new class since it can be extended easily for problem/ release custom fields as well.

  sidekiq_options queue: :itil_field_update

  def perform(args)
    account = Account.current
    field_names = []
    field_ids = []
    cust_plan_fields = account.change_planning_fields.where(id: (args[:custom_field_ids] || args[:custom_field_id]))
    cust_plan_fields.each do |field|
      field_ids << field.id
      field_names << field.name
    end
    Itil::ChangeAnalysisPlan.where(field_id: field_ids, account_id: account.id).destroy_all
    planning_templates = Itil::FormTemplate.where(template_type: nil, name: field_names, account_id: account.id)
    planning_templates.destroy_all
    cust_plan_fields.destroy_all
    account.clear_change_planning_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeAnalysisField', workspace_id: args[:workspace_id])
  end

end