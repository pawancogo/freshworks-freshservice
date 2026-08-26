# frozen_string_literal: true

module Integration
  module Admin
    # Shared payload + setup helpers for instance-management business-rules request specs
    # (`im_br_ticket_request_spec.rb`, `im_br_change_request_spec.rb`).
    module ImBrInstanceManagementHelpers
      def restore_test_context
        @account.make_current
        ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
        ws&.make_current
      end

      def base_conditions(module_name, group_ids, dept_ids)
        [
          { 'name' => 'subject', 'value' => 'global rule', 'operator' => 'contains', 'evaluate_on' => module_name },
          { 'name' => 'status', 'value' => %w[4 5], 'operator' => 'does_not_include', 'evaluate_on' => module_name },
          { 'name' => 'impact', 'value' => '2', 'operator' => 'is', 'evaluate_on' => module_name },
          { 'name' => 'priority', 'operator' => 'is_not_empty', 'evaluate_on' => module_name },
          { 'name' => 'group_id', 'value' => [group_ids[0].to_s, group_ids[1].to_s],
            'operator' => 'includes', 'evaluate_on' => module_name },
          { 'name' => 'department_id', 'value' => [dept_ids[0].to_s, dept_ids[1].to_s],
            'operator' => 'does_not_include', 'evaluate_on' => module_name },
          { 'name' => 'category', 'value' => ['Employee Benefits', 'Employee Records and Documents',
                                               'Employee Onboarding/Offboarding'],
            'operator' => 'does_not_include', 'evaluate_on' => module_name },
          { 'name' => 'sub_category', 'value' => ['Health Insurance', 'Life Insurance', 'Financial Assistance'],
            'operator' => 'does_not_include', 'evaluate_on' => module_name },
          { 'name' => 'item_category', 'value' => 'Mac', 'operator' => 'is', 'evaluate_on' => module_name }
        ]
      end

      def module_specific_conditions(module_name, agent_ids)
        if module_name == 'ticket'
          [
            { 'name' => 'source', 'value' => %w[6 8 7], 'operator' => 'does_not_include', 'evaluate_on' => module_name },
            { 'name' => 'urgency', 'value' => '3', 'operator' => 'is_not', 'evaluate_on' => module_name },
            { 'name' => 'responder_id', 'value' => [agent_ids[0].to_s],
              'operator' => 'includes', 'evaluate_on' => module_name }
          ]
        else
          [
            { 'name' => 'change_type', 'value' => %w[1 2], 'operator' => 'includes', 'evaluate_on' => module_name },
            { 'name' => 'risk', 'value' => %w[1 2], 'operator' => 'includes', 'evaluate_on' => module_name },
            { 'name' => 'owner_id', 'value' => [agent_ids[0].to_s],
              'operator' => 'includes', 'evaluate_on' => module_name }
          ]
        end
      end

      def build_condition_br_payload(module_name, group_ids, dept_ids, agent_ids)
        conditions = base_conditions(module_name, group_ids, dept_ids)
        conditions.concat(module_specific_conditions(module_name, agent_ids))

        {
          name: "#{module_name} BR1_cond_#{SecureRandom.hex(4)}",
          module_type: module_name,
          user_type: 'agent',
          form_type: 'new_form',
          description: 'Business rules with all fields in condition',
          condition_data: { 'all' => conditions },
          action_data: { 'action' => [{ 'name' => ['Validation message edited'], 'property' => 'message' }] },
          is_reversible: true,
          is_validation: true,
          state: 'active',
          rule_type: 'both'
        }
      end

      def current_user_conditions(module_name, dept_ids, agent_ids, location_ids)
        [
          { 'name' => 'subject', 'value' => 'rule', 'operator' => 'contains', 'evaluate_on' => module_name },
          { 'name' => 'first_name', 'value' => 'Happy', 'operator' => 'contains', 'evaluate_on' => 'current_user' },
          { 'name' => 'last_name', 'value' => 'New', 'operator' => 'starts_with', 'evaluate_on' => 'current_user' },
          { 'name' => 'job_title', 'value' => 'QA', 'operator' => 'starts_with', 'evaluate_on' => 'current_user' },
          { 'name' => 'phone', 'operator' => 'is_not_empty', 'evaluate_on' => 'current_user' },
          { 'name' => 'mobile', 'operator' => 'is_empty', 'evaluate_on' => 'current_user' },
          { 'name' => 'time_zone', 'value' => ['Greenland', 'Buenos Aires'],
            'operator' => 'includes', 'evaluate_on' => 'current_user' },
          { 'name' => 'language', 'value' => %w[it es], 'operator' => 'includes', 'evaluate_on' => 'current_user' },
          { 'name' => 'email', 'value' => 'yahoo.com', 'operator' => 'does_not_contain',
            'evaluate_on' => 'current_user' },
          { 'name' => 'department_head', 'operator' => 'not_selected', 'evaluate_on' => 'current_user' },
          { 'name' => 'change_department_head', 'operator' => 'selected', 'evaluate_on' => 'current_user' },
          { 'name' => 'time_format', 'value' => '24h', 'operator' => 'is_not', 'evaluate_on' => 'current_user' },
          { 'name' => 'vip_user', 'operator' => 'not_selected', 'evaluate_on' => 'current_user' },
          { 'name' => 'location_id', 'value' => [location_ids[0].to_s],
            'operator' => 'includes', 'evaluate_on' => 'current_user' },
          { 'name' => 'role_ids', 'operator' => 'is_empty', 'evaluate_on' => 'current_user' },
          { 'name' => 'department_ids', 'value' => [dept_ids[0].to_s, dept_ids[1].to_s],
            'operator' => 'does_not_include', 'evaluate_on' => 'current_user' },
          { 'name' => 'reporting_manager_id', 'value' => [agent_ids[1].to_s],
            'operator' => 'does_not_include', 'evaluate_on' => 'current_user' }
        ]
      end

      def module_actions(module_name)
        actions = [
          { 'name' => %w[status impact priority group_id department_id category attachment_ids config_item_ids],
            'property' => 'show', 'execute_on' => { 'group_id' => %w[default move] } }
        ]

        if module_name == 'change'
          actions << { 'name' => %w[change_type risk planned_start_date planned_end_date change_reason
                                   change_window_id owner_id change_impact change_plan backout_plan
                                   approval_request],
                       'property' => 'show' }
        end

        actions
      end

      def build_action_br_payload(module_name, group_ids, dept_ids, agent_ids, location_ids)
        conditions = current_user_conditions(module_name, dept_ids, agent_ids, location_ids)
        actions = module_actions(module_name)

        {
          name: "#{module_name} BR2_action_#{SecureRandom.hex(4)}",
          module_type: module_name,
          user_type: 'both',
          form_type: 'both',
          description: 'Business rules with all fields in action',
          condition_data: { 'any' => conditions },
          action_data: { 'action' => actions },
          is_reversible: true,
          is_validation: false,
          state: 'active',
          rule_type: 'both'
        }
      end

      def build_simple_br_payload(module_name)
        {
          name: "#{module_name} Simple BR_#{SecureRandom.hex(4)}",
          module_type: module_name,
          user_type: 'agent',
          form_type: 'new_form',
          description: 'Simple business rule for delete test',
          condition_data: {
            'all' => [
              { 'name' => 'subject', 'value' => 'global rule', 'operator' => 'contains', 'evaluate_on' => module_name },
              { 'name' => 'status', 'value' => %w[4 5], 'operator' => 'does_not_include',
                'evaluate_on' => module_name }
            ]
          },
          action_data: { 'action' => [{ 'name' => ['Validation message edited'], 'property' => 'message' }] },
          is_reversible: true,
          is_validation: true,
          state: 'active',
          rule_type: 'client_side'
        }
      end

      def build_validation_br_payload(module_name)
        {
          name: "#{module_name} Validation BR_#{SecureRandom.hex(4)}",
          module_type: module_name,
          user_type: 'agent',
          form_type: 'new_form',
          description: 'Validation BR for execution test',
          condition_data: {
            'all' => [
              { 'name' => 'subject', 'value' => 'exec check', 'operator' => 'contains', 'evaluate_on' => module_name },
              { 'name' => 'impact', 'value' => '2', 'operator' => 'is', 'evaluate_on' => module_name }
            ]
          },
          action_data: { 'action' => [{ 'name' => ['Validation message edited'], 'property' => 'message' }] },
          is_reversible: true,
          is_validation: true,
          state: 'active',
          rule_type: 'both'
        }
      end

      def setup_groups(count: 4)
        Array.new(count) do |i|
          restore_test_context
          group = @account.groups.create!(name: "br_grp_#{i}_#{SecureRandom.hex(3)}")
          group.id
        end
      end

      # Private `/api/_/departments` expects session cookie auth (matches department_create_spec),
      # not Basic auth — passing v2_headers yields errors and no top-level department key.
      def setup_departments(count: 3)
        dept_headers = {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'HTTP_COOKIE' => generate_cookie(admin_user)
        }
        Array.new(count) do |i|
          restore_test_context
          create_department(name: "br_dept_#{i}_#{SecureRandom.hex(3)}", headers: dept_headers)
          json = parse_response_body
          json.dig('department', 'id')
        end
      end

      def setup_agents(count: 3, group_ids: [])
        Array.new(count) do |i|
          restore_test_context
          rid = @account.roles.find_by!(name: 'IT Agent').id
          roles = [{ role_id: rid, assignment_scope: 'entire_helpdesk' }]
          json = create_agent(
            email: "br_agent_#{i}_#{SecureRandom.hex(4)}@test.com",
            first_name: 'br_agent',
            roles: roles,
            headers: v2_headers,
            last_name: i.to_s,
            member_of: group_ids[0..2].presence || []
          )
          json&.dig('agent', 'id')
        end
      end

      def setup_locations(count: 3)
        Array.new(count) do |i|
          restore_test_context
          post '/api/v2/locations',
               params: { api_location: { name: "br_loc_#{i}_#{SecureRandom.hex(3)}" } }.to_json,
               headers: v2_headers
          json = JSON.parse(response.body)
          json['location']['id']
        end
      end

      def assert_br_fields(actual_br, expected_attrs, skip_keys: %w[condition_data action_data workspace_id])
        expected_attrs.each do |key, value|
          str_key = key.to_s
          next if skip_keys.include?(str_key)

          expect(actual_br[str_key]).to eql(value),
            "Expected #{str_key} to be #{value.inspect}, got #{actual_br[str_key].inspect}"
        end
      end
    end
  end
end
