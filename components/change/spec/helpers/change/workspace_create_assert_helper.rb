# frozen_string_literal: true

module Change
  module WorkspaceCreateAssertHelper
    def custom_field_assert(params, custom_field_name, custom_date = false)
      assert_response 201
      change = parse_response(@response.body)['change']
      assert_equal change['workspace_id'], primary_workspace.display_id
      assert_equal change['custom_fields'][custom_field_name], params['custom_fields'][custom_field_name] unless custom_date
      assert_equal change['custom_fields'][custom_field_name].to_time.in_time_zone(current_user.time_zone).to_s, params['custom_fields'][custom_field_name].to_s if custom_date
    end

    def nested_field_assert(params, custom_field_name, custom_field)
      custom_field_assert(params, custom_field_name, false)
      change = parse_response(@response.body)['change']
      custom_field.nested_levels.each do |field|
        assert_equal change['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
        assert_equal change['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
      end
    end

    def custom_planning_field_assert(params, custom_field_name)
      assert_response 201
      change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
      plan_field_model = change.send("#{custom_field_name}")
      assert_equal change.workspace_id, primary_workspace.display_id
      assert_equal plan_field_model.description, params['planning_fields'][custom_field_name][:description]
    end

    def default_planning_fields_assert(params)
      assert_response 201
      change = @account.itil_changes.find_by(display_id: parse_response(@response.body)['change']['id'])
      assert_equal change.workspace_id, primary_workspace.display_id
      default_planning_field_assert_helper(params, change)
    end

    def default_planning_field_assert_helper(params, change)
      %w(change_reason change_impact change_plan backout_plan).each do |plan_field|
        plan_field_model = change.send("#{plan_field}")
        assert_equal plan_field_model.description, params[plan_field.to_sym][:description]
      end
    end

    def attachment_assert(attachment)
      assert_response 201
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(display_id: result['change']['id'])
      assert_equal change.workspace_id, primary_workspace.display_id
      assert_equal change.id, attachment&.reload.attachable_id
      assert_equal attachment&.attachable_type, 'Itil::Change'
    end

    def cloud_attachment_assert
      assert_response 201
      result = parse_response(@response.body)
      change = @account.itil_changes.find_by(display_id: result['change']['id'])
      assert_equal change.workspace_id, primary_workspace.display_id
      cloud_file_change_ids = Helpdesk::CloudFile.where(droppable_id: change.id, droppable_type: 'Itil::Change').map(&:droppable_id)
      assert cloud_file_change_ids.include?(change.id)
    end

    def group_agent_assert(group = nil, user = nil)
      result = parse_response(@response.body)
      assert_equal result['change']['workspace_id'], primary_workspace.display_id
      assert_equal result['change']['group_id'], group.id if group
      assert_equal result['change']['agent_id'], user.id if user
    end

    def assert_for_create_change_and_associate_with_ticket(ticket, result, change)
      assert_response 201
      assert_equal result['change']['workspace_id'], primary_workspace.display_id
      assert_equal ticket.reload.changes_attribute_for_getter, [change.id]
    end
  end
end
