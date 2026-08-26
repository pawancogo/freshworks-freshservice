module Itil::ReleaseHelper
  def create_release(params = {}, group = nil)
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless requester_id
      user = add_new_user(@account, skip_user_activation_email: true)
      requester_id = user.id
    end
    subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
    account_id =  group ? group.account_id : @account.id
    test_release = FactoryBot.build(:itil_release,
                                      status: params[:status] || 1,
                                      display_id: params[:display_id], 
                                      requester_id:  requester_id,
                                      subject: subject,
                                      account_id: account_id,
                                      change_id: params[:change_id],
                                      owner_id: params[:owner_id],
                                      workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
                                      planned_start_date: params[:planned_start_date] || DateTime.now.utc.iso8601,
                                      planned_end_date: params[:planned_end_date] || DateTime.now.days_since(1).utc.iso8601,
                                      planned_effort: params[:planned_effort])
    test_release.build_release_body(description: Faker::Lorem.paragraph)
    if params[:attachments]
      test_release.attachments.build(content: params[:attachments][:resource],
                                     description: params[:attachments][:description],
                                     account_id: test_release.account_id)
    end
    test_release.group_id = group ? group.id : nil
    test_release.save
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    test_release
  end

  def update_release_state params
    release_state = params[:release].release_state
    release_state.assigned_at = params[:assigned_at] if params[:assigned_at]
    release_state.onhold_at = params[:onhold_at] if params[:onhold_at]
    release_state.inprogress_at = params[:inprogress_at] if params[:inprogress_at]
    release_state.incomplete_at = params[:incomplete_at] if params[:incomplete_at]
    release_state.completed_at = params[:completed_at] if params[:completed_at]
    release_state.save
  end

  def release_params(params = {})
        {
            subject: params[:subject] || "New Problem #{(Time.zone.now.to_f*1000).to_i}",
            status: "2",
            priority: "1",
            group_id: "",
            department_id: params[:department_id],
            release_body_attributes: {"description_html"=>"<p>Testing</p>"}
        }
    end

  def release_associations_count(item)
    associations_count = 0
    assoc_modules = []
    associations_count += item.list_changes.visible.size
    assoc_modules << 'change' if associations_count > 0
    [associations_count, assoc_modules]
  end

  def release_api_params(params = {})
    {
      subject: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.words(number: 10).join(' '),
      status: params[:status] || 1,
      priority: 1,
      planned_start_date: DateTime.now.utc.iso8601,
      planned_end_date: (DateTime.now + 1.day).utc.iso8601,
      release_type: 1
    }
  end

  def build_ember_index_params(params = {})
    params_hash = {
      filter: (params[:filter] || 'all'),
      include: (params[:include] || 'requester, release_status, agent, department, group'),
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1'),
      version: '_',
      type: 'RELEASE'
    }
    params_hash[:query_hash] = params[:query_hash] if params[:query_hash]
    params_hash[:only] = params[:only] if params[:only]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash
  end

  def build_public_index(params = {})
    params_hash = {
      order_by: (params[:order_by] || 'created_at'),
      order_type: (params[:order_type] || 'asc'),
      page: (params[:page] || '1'),
      type: 'RELEASE'
    }
    params_hash[:include] = params[:include] if params[:include]
    params_hash[:filter_name] = params[:filter_name] if params[:filter_name]
    params_hash[:requester_id] = params[:requester_id] if params[:requester_id]
    params_hash[:email] = params[:email] if params[:email]
    params_hash
  end

  def get_asset_item
    item_type = @account.ci_types.first
    config_item = item_type.config_items.build(name: Faker::Name.name)
    config_item.save!
    config_item
  end

  def map_central_to_search_v2_payload(central_payload)
    model_properties = central_payload[:model_properties].with_indifferent_access
    model_assoc_properties = central_payload[:associations].with_indifferent_access
    mod_association_fields = model_properties.delete('release_association_fields') || {}
    model_properties = model_properties.merge(mod_association_fields)
    processed_extra_hash = {
      release_type: model_properties[:release_type][:id],
      release_type_name: model_properties[:release_type][:name],
      department_name: model_properties[:department] && model_properties[:department][:name],
      workspace_name: model_assoc_properties[:workspace] && model_assoc_properties[:workspace][:name],
      requester_name: model_assoc_properties[:requester][:name],
      group_name: model_properties[:group] && model_properties[:group][:name],
      priority: model_properties[:priority] && model_properties[:priority][:id],
      priority_name: model_properties[:priority] && model_properties[:priority][:name],
      status: model_properties[:status] && model_properties[:status][:id],
      status_name: model_properties[:status] && model_properties[:status][:name],
      completed_date: model_properties[:completed_at],
    }
    model_properties.merge(processed_extra_hash)
  end

  def export_params_constructor
    {
      data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
      state_filter: 'created_at',
      date_filter: '30',
      start_date: '',
      end_date: '',
      export_fields: {
        display_id: 'Release Id', subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', department_name: 'Department',
        owner: 'Agent Name', group_name: 'Group', created_at: 'Created Time',
        completed_at: 'Completed Time', updated_at: 'Last Updated Time', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item',
        planned_start_date: 'Planned Start Date', planned_end_date: 'Planned End Date', rel_type_name: 'Release Type'
      },
      custom_fields: {}
    }
  end

  def create_entity(params = {}, group = nil)
    create_release(params, group)
  end
end
