module Change::ChangesTestHelper
  include GroupHelper
  include EmailConfigsHelper

  def change_pattern(expected_output = {}, ignore_extra_keys = true, change)
    description_html = format_html(change, expected_output[:description]) if expected_output[:description]
    puts response.body
    if request[:action]=="update" || request[:action]=="create"
      change.reload
    end
    {
      change: {
        description_text: change.description || nil,
        description: change.description_html || nil,
        id: change.display_id || nil,
        group_id:  expected_output[:group_id] || change.group_id || nil,
        priority:  expected_output[:priority] || change.priority ||nil,
        requester_id:  expected_output[:requester_id] || change.requester_id || nil,
        status: expected_output[:status] || change.status || nil,
        subject:  expected_output[:subject] || change.subject || nil,
        department_id: expected_output[:department_id] || change.department_id || nil,
        impact: expected_output[:impact] || change.impact || nil,
        risk: expected_output[:risk] || change.risk || nil,
        agent_id: expected_output[:agent_id] || change.owner_id || nil,
        approval_status: expected_output[:approval_status] || change.approval_status || nil,
        change_type:  expected_output[:change_type] || change.change_type || nil,
        planned_start_date: change.planned_start_date || nil,
        planned_end_date: change.planned_end_date || nil,
        planned_effort: change.planned_effort || nil,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        category: expected_output[:category] || change.category || nil,
        sub_category: expected_output[:sub_category] || change.sub_category || nil,
        item_category: expected_output[:item_category] || change.item_category || nil,
        change_window_id: expected_output[:change_window_id] || change.change_window_id,
        workspace_id: expected_output[:workspace_id] || change.workspace_id,
        custom_fields: change.custom_field_hash_api_v2,
        planning_fields: change.planning_reason,
        maintenance_window: change.change_window.nil? ? {} : Change::ChangeWindowBlueprint.render_as_hash(change.change_window, {view: :change_public_api}),
        blackout_window: change.blackout_window.nil? ? {} : Change::ChangeWindowBlueprint.render_as_hash(change.blackout_window, {view: :change_public_api}),
        assets: change.config_items.present? ? Asset::ConfigItemBlueprint.render_as_hash(change.config_items, {view: :pcr_public_api_show}) : [],
        impacted_services: change.config_service_items.present? ? Asset::ConfigItemBlueprint.render_as_hash(change.config_service_items, {view: :pcr_public_api_show}) : [],
        attachments: change.attachments.present? ? Helpdesk::AttachmentBlueprint.render_as_hash(change.attachments, { view: :public_api }) : [],
        tasks_dependency_type: change.tasks_dependency_type.nil? ? Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency] : change.tasks_dependency_type,
        due_by: change.due_by || nil
      }
    }
  end

  def create_change_window(params={})
    change_event = @account.change_events.build(params[:change_event] || { event_type: 1, additional_info: {}, criteria: {} })
    change_event.account_id = @account.id
    change_event.save!
    change_window = @account.change_windows.build(:name => Faker::Lorem.words(number: 10).join(' '),
                                      :description  => Faker::Lorem.paragraph,
                                      :start_time => (Time.now + 1.hour).utc,
                                      :end_time => (Time.now + 2.hour).utc,
                                                  :last_updated_by => @account.agents.first.id
                                      )
    change_window.account_id = @account.id
    change_window.change_event = change_event
    change_window.workspace_id = params[:workspace_id] if params[:workspace_id].present?
    change_window.save
    change_window
  end

  def build_private_index_params(params = {})
    stub_private_api
    params_hash = {
      filter: (params[:filter] || 'all'),
      include: (params[:include] || 'requester, change_status, agent, department, group'),
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1'),
      version: '_',
      type: 'CHANGE'
    }
    params_hash[:query_hash] = params[:query_hash] if params[:query_hash]
    params_hash[:advanced_query_hash] = params[:advanced_query_hash] if params[:advanced_query_hash]
    params_hash[:workspace_id] = params[:workspace_id] if params[:workspace_id]
    params_hash[:only] = params[:only] if params[:only]
    params_hash[:fallback] = params[:fallback] if params[:fallback]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash
  end

  def change_custom_field_model_changes(field, value, deleted_ids = nil, nullified = false)
    model_changes = {
      id: field.id,
      name: field.label,
      value: value,
      api_name: field.field_display_name
    }
    model_changes[:deleted_ids] = deleted_ids if deleted_ids
    model_changes[:nullified] = true if nullified
    model_changes
  end

  def change_lookup_field_model_changes(field, data_source, value, deleted_ids = nil, old_value = nil, new_val = nil, nullified = false)
    model_changes = {
      id: field.id,
      datasource: data_source,
      name: field.label,
      value: value,
      api_name: field.field_display_name
    }
    model_changes[:value_hash] = [old_value , new_val] unless new_val.nil?
    model_changes[:nullified] = true if nullified
    model_changes[:deleted_ids] = deleted_ids if deleted_ids
    model_changes
  end
end
