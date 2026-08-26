# frozen_string_literal: true

module Release
  module WorkspaceCreateAssertHelper
    def custom_field_assert(params, custom_field_name, custom_date = false)
      assert_response 201
      release = parse_response(@response.body)['release']
      assert_equal release['workspace_id'], primary_workspace.display_id
      assert_equal release['custom_fields'][custom_field_name], params['custom_fields'][custom_field_name] unless custom_date
      assert_equal release['custom_fields'][custom_field_name].to_time.in_time_zone(current_user.time_zone).to_s, params['custom_fields'][custom_field_name].to_s if custom_date
    end

    def nested_field_assert(params, custom_field_name, custom_field)
      custom_field_assert(params, custom_field_name, false)
      release = parse_response(@response.body)['release']
      custom_field.nested_levels.each do |field|
        assert_equal release['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
        assert_equal release['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
      end
    end

    def group_agent_assert(group = nil, user = nil)
      result = parse_response(@response.body)
      assert_equal result['release']['workspace_id'], primary_workspace.display_id
      assert_equal result['release']['group_id'], group.id if group
      assert_equal result['release']['agent_id'], user.id if user
    end
  end
end
