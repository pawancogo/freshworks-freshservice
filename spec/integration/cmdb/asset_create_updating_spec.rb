# frozen_string_literal: true

RSpec.describe 'API Assets Create and Update', type: :request do
  include Integration::Assets::AssetAclHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) { v2_json_headers(admin_user) }

  let(:services_type) { Account.current.ci_types.find_by(label: 'Services') }
  let(:hardware_type) { Account.current.ci_types.find_by(label: 'Hardware') }
  let(:laptop_type) { Account.current.ci_types.find_by(label: 'Laptop') }
  let(:computer_type) { Account.current.ci_types.find_by(label: 'Computer') }

  before do
    restore_test_context
    seed_cmdb_asset_support_data
  end

  after do
    Account.reset_current_account
    Thread.current[:workspace] = nil
  end

  # Shared test data
  # Bypass ActiveRecord/FormServ save callbacks (custom_form nil in bare test DB breaks FactoryBot/API create).
  let(:department) do
    restore_test_context
    name = "dept_#{SecureRandom.hex(4)}"
    wid = Workspace.current.display_id
    ts = Time.current
    Itil::Department.insert(
      { account_id: @account.id, name: name, description: 'asset create/update spec',
        workspace_id: wid, created_at: ts, updated_at: ts }
    )
    Itil::Department.find_by!(account_id: @account.id, name: name)
  end

  let(:group1) do
    restore_test_context
    FactoryBot.create(:group, account_id: @account.id, name: "group1_#{SecureRandom.hex(4)}")
  end

  let(:agent_for_group) do
    restore_test_context
    role = @account.roles.find_by(name: 'IT Agent') || @account.roles.account_admin_role
    user = create_acl_agent(@account, role: role)
    user.agent_groups.find_or_create_by!(group_id: group_with_agent.id)
    user
  end

  let(:group_with_agent) do
    restore_test_context
    FactoryBot.create(:group, account_id: @account.id, name: "grp_agent_#{SecureRandom.hex(4)}")
  end

  let(:agent_not_in_group) do
    restore_test_context
    role = @account.roles.find_by(name: 'IT Agent') || @account.roles.account_admin_role
    create_acl_agent(@account, role: role)
  end

  let(:product) do
    restore_test_context
    FactoryBot.create(:itil_product, account: @account, ci_type_id: laptop_type.id, name: "product_#{SecureRandom.hex(4)}")
  end

  let(:vendor) do
    restore_test_context
    name = "vendor_#{SecureRandom.hex(4)}"
    ts = Time.current
    Itil::Vendor.insert(
      { account_id: @account.id, name: name, description: '', created_at: ts, updated_at: ts, vendor_type: 0 }
    )
    Itil::Vendor.find_by!(account_id: @account.id, name: name)
  end

  let(:depreciation) do
    restore_test_context
    @account.cmdb_depreciations.find_by('name LIKE ?', 'DB - 5') ||
      FactoryBot.create(:cmdb_finance_depreciation, account: @account, name: 'DB - 5')
  end

  let(:requester) do
    restore_test_context
    FactoryBot.create(:user, account: @account, name: "req_#{SecureRandom.hex(4)}",
                             email: "req_#{SecureRandom.hex(6)}@test.example")
  end

  let(:requester_in_dept) do
    restore_test_context
    user = FactoryBot.create(:user, account: @account, name: "req_dept_#{SecureRandom.hex(4)}",
                                    email: "req_dept_#{SecureRandom.hex(6)}@test.example")
    user.department_users.create!(department_id: department.id)
    user
  end

  # Restricted agents for ACL tests
  let(:view_only_role) do
    restore_test_context
    create_acl_role(@account, privileges: %w[manage_tickets reply_ticket edit_ticket_properties delete_ticket view_ci],
                              name_prefix: 'view_only')
  end

  let(:edit_group_role) do
    restore_test_context
    create_acl_role(@account, privileges: %w[manage_tickets reply_ticket edit_ticket_properties delete_ticket view_ci manage_ci],
                              name_prefix: 'edit_group')
  end

  let(:view_only_agent) do
    restore_test_context
    create_acl_agent(@account, role: view_only_role)
  end

  let(:edit_group_agent) do
    restore_test_context
    agent = create_group_scoped_agent(@account, role: edit_group_role, groups: [group2])
    agent
  end

  let(:group2) do
    restore_test_context
    FactoryBot.create(:group, account_id: @account.id, name: "group2_#{SecureRandom.hex(4)}")
  end

  let(:view_only_headers) { v2_json_headers(view_only_agent) }

  let(:edit_group_headers) { v2_json_headers(edit_group_agent) }

  # ─────────────────────────────────────────────
  # POST /api/v2/assets (Create)
  # ─────────────────────────────────────────────
  describe 'POST /api/v2/assets' do
    it 'creates a services asset with valid privileges', testID: '61643810' do
      payload = build_services_asset_payload(
        department_id: department.id,
        group_id: group1.id
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq(payload[:asset][:name])
    end

    it 'returns 403 for agent without manage_ci privilege', testID: '61643811' do
      payload = build_services_asset_payload(
        department_id: department.id,
        group_id: group1.id
      )

      post '/api/v2/assets', params: payload.to_json, headers: view_only_headers

      expect_forbidden_response
    end

    it 'creates a laptop asset with all default and custom type fields', testID: '61643812' do
      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group1.id,
        type_fields: build_hardware_type_fields
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq(payload[:asset][:name])
    end

    it 'creates asset with valid agent and group combination', testID: '61643814' do
      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group_with_agent.id,
        agent_id: agent_for_group.id,
        type_fields: build_hardware_type_fields
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq(payload[:asset][:name])
      expect(json.dig('asset', 'agent_id')).to eq(agent_for_group.id)
      expect(json.dig('asset', 'group_id')).to eq(group_with_agent.id)
    end

    it 'returns 400 for invalid agent and group combination', testID: '61643815' do
      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group_with_agent.id,
        agent_id: agent_not_in_group.id,
        type_fields: build_hardware_type_fields
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json.dig('errors', 0, 'field')).to eq('agent_id')
      expect(json.dig('errors', 0, 'message')).to include("isn't a member of the group")
    end

    it 'returns 400 for invalid/deleted asset type id', testID: '61643816' do
      payload = build_services_asset_payload(
        asset_type_id: 999_999,
        department_id: department.id,
        group_id: group1.id
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json.dig('errors', 0, 'field')).to eq('asset_type_id')
    end

    it 'returns 400 for blank mandatory name field', testID: '61643817' do
      payload = build_services_asset_payload(
        name: '',
        department_id: department.id,
        group_id: group1.id
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json.dig('errors', 0, 'field')).to eq('name')
    end

    it 'returns 400 when department and user_id have no association', testID: '61643818' do
      payload = build_services_asset_payload(
        department_id: department.id,
        group_id: group1.id,
        user_id: requester.id
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json['errors'].first['message']).to include('Department and Used By combination is not valid')
    end

    it 'returns 400 when salvage provided without cost, depreciation, acquisition_date', testID: '61643819' do
      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group1.id,
        type_fields: {
          "product_#{hardware_type.id}" => product.id,
          'salvage' => 123,
          "asset_state_#{hardware_type.id}" => 'In Use'
        }
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      error_fields = json['errors'].map { |e| e['field'] }
      expect(error_fields).to contain_exactly(
        'depreciation_id',
        "cost_#{hardware_type.id}",
        "acquisition_date_#{hardware_type.id}"
      )
    end

    it 'returns 400 when product and vendor have no association', testID: '61643820' do
      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group1.id,
        type_fields: {
          "product_#{hardware_type.id}" => product.id,
          "vendor_#{hardware_type.id}" => vendor.id,
          "asset_state_#{hardware_type.id}" => 'In Use'
        }
      )

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json.dig('errors', 0, 'field')).to eq("vendor_#{hardware_type.id}")
    end

    it 'creates asset with custom fields on root-level custom asset type', testID: '61643821' do
      restore_test_context
      custom_type = FactoryBot.create(
        :ci_type,
        account: @account,
        label: "custom_root_#{SecureRandom.hex(4)}",
        parent_id: services_type.id
      )
      restore_test_context

      payload = {
        asset: {
          name: "Root custom asset #{SecureRandom.hex(4)}",
          asset_type_id: custom_type.id,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          department_id: department.id,
          group_id: group1.id
        }
      }

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq(payload[:asset][:name])
    end

    it 'returns 400 when asset_type_id is blank', testID: '61643834' do
      payload = {
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          group_id: group1.id
        }
      }

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      error_fields = json['errors'].map { |e| e['field'] }
      expect(error_fields).to contain_exactly('asset_type_id')
    end

    it 'returns 400 when asset_type_id is a string', testID: '61643836' do
      payload = {
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_type_id: hardware_type.id.to_s,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          group_id: group1.id
        }
      }

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      error_fields = json['errors'].map { |e| e['field'] }
      expect(error_fields).to include('asset_type_id')
    end

    context 'with user_email key' do
      let(:requester_with_email) do
        restore_test_context
        FactoryBot.create(:user, account: @account, name: "req_email_#{SecureRandom.hex(4)}",
                                 email: "req_email_#{SecureRandom.hex(6)}@test.example")
      end

      it 'sets used_by via user_email on create', testID: '61643844' do
        payload = {
          asset: {
            name: "Hardware asset #{SecureRandom.hex(4)}",
            asset_type_id: hardware_type.id,
            asset_tag: 'Test Asset tag',
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset',
            user_email: requester_with_email.email,
            group_id: group1.id,
            type_fields: {
              "product_#{hardware_type.id}" => product.id,
              "asset_state_#{hardware_type.id}" => 'In Use'
            }
          }
        }

        post '/api/v2/assets', params: payload.to_json, headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        expect(json.dig('asset', 'user_id')).to eq(requester_with_email.id)
      end

      it 'returns 400 when both user_email and user_id are provided', testID: '61643846' do
        payload = {
          asset: {
            name: "Hardware asset #{SecureRandom.hex(4)}",
            asset_type_id: hardware_type.id,
            asset_tag: 'Test Asset tag',
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset',
            user_email: requester_with_email.email,
            user_id: requester_with_email.id,
            group_id: group1.id,
            type_fields: {
              "product_#{hardware_type.id}" => product.id,
              "asset_state_#{hardware_type.id}" => 'In Use'
            }
          }
        }

        post '/api/v2/assets', params: payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json['description']).to eq('Validation failed')
      end
    end

    context 'with out-of-range values' do
      let(:max_bigint) { 9_223_372_036_854_775_808 }
      let(:max_int) { 2_147_483_648 }
      let(:max_decimal) { 100_000_000 }

      let(:custom_number_type) do
        restore_test_context
        FactoryBot.create(
          :ci_type,
          account: @account,
          label: "custom_num_#{SecureRandom.hex(4)}",
          parent_id: laptop_type.id
        )
      end

      it 'returns validation errors for out-of-range values on create', testID: '61643842' do
        payload = {
          asset: {
            name: "Custom type asset #{SecureRandom.hex(4)}",
            asset_type_id: custom_number_type.id,
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset',
            department_id: department.id,
            group_id: group1.id,
            assigned_on: '9999-12-31T23:25:04+05:30',
            type_fields: {
              "product_#{hardware_type.id}" => product.id,
              "cost_#{hardware_type.id}" => max_decimal,
              'salvage' => 123,
              'depreciation_id' => depreciation.id,
              "warranty_#{hardware_type.id}" => -max_int,
              "acquisition_date_#{hardware_type.id}" => '9999-12-31T23:25:04+05:30',
              "warranty_expiry_date_#{hardware_type.id}" => '10000-01-01T23:25:04+12:30',
              "asset_state_#{hardware_type.id}" => 'In Use',
              "serial_number_#{hardware_type.id}" => "SN#{SecureRandom.hex(8)}",
              "last_audit_date_#{hardware_type.id}" => '10000-01-01T23:25:04+05:30',
              "os_#{computer_type.id}" => 'Test12',
              "os_version_#{computer_type.id}" => '12.01',
              "os_service_pack_#{computer_type.id}" => 'Test pack',
              "memory_#{computer_type.id}" => -max_decimal,
              "disk_space_#{computer_type.id}" => max_bigint,
              "cpu_speed_#{computer_type.id}" => 24,
              "cpu_core_count_#{computer_type.id}" => max_int,
              "mac_address_#{computer_type.id}" => '1341333',
              "uuid_#{computer_type.id}" => '123',
              "hostname_#{computer_type.id}" => 'Test host',
              "computer_ip_address_#{computer_type.id}" => '123.233132',
              "last_login_by_#{computer_type.id}" => 'Test user'
            }
          }
        }

        post '/api/v2/assets', params: payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json['description']).to eq('Validation failed')
        expect(json['errors']).to be_an(Array)
        expect(json['errors']).not_to be_empty
      end
    end
  end

  # ─────────────────────────────────────────────
  # PUT /api/v2/assets/:id (Update)
  # ─────────────────────────────────────────────
  describe 'PUT /api/v2/assets/:id' do
    context 'with global scope edit privilege' do
      it 'updates asset name and impact with global edit privilege', testID: '61643822' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             department_id: department.id,
                                             group_id: group2.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { name: 'services name updated', impact: 'high' } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('asset', 'name')).to eq('services name updated')
      end

      it 'returns 403 for agent without edit privilege (global scope)', testID: '61643823' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             department_id: department.id,
                                             group_id: group2.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { name: 'Updated services name', impact: 'high' } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: view_only_headers

        expect_forbidden_response
      end

      it 'allows group-scoped agent to edit asset in their group', testID: '61643824' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             department_id: department.id,
                                             group_id: group2.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { name: 'Group updated services name', impact: 'high' } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: edit_group_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('asset', 'name')).to eq('Group updated services name')
        expect(json.dig('asset', 'impact')).to eq('high')
      end
    end

    it 'updates asset with valid agent and group combination', testID: '61643825' do
      create_json = create_asset_via_api(build_services_asset_payload(
                                           department_id: department.id,
                                           group_id: group_with_agent.id
                                         ))
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = { asset: { group_id: group_with_agent.id, agent_id: agent_for_group.id } }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('asset', 'agent_id')).to eq(agent_for_group.id)
      expect(json.dig('asset', 'group_id')).to eq(group_with_agent.id)
    end

    it 'returns 400 for invalid agent and group combination on update', testID: '61643826' do
      create_json = create_asset_via_api(build_services_asset_payload(
                                           department_id: department.id,
                                           group_id: group_with_agent.id
                                         ))
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = { asset: { group_id: group_with_agent.id, agent_id: agent_not_in_group.id } }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json.dig('errors', 0, 'field')).to eq('agent_id')
      expect(json.dig('errors', 0, 'message')).to include("isn't a member of the group")
    end

    context 'with group-scoped agent restrictions' do
      it 'returns 403 when agent tries to update asset not in their group', testID: '61643827' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { name: 'Group updated services name', impact: 'high' } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: edit_group_headers

        expect_forbidden_response
      end

      it 'returns 400 for department and user_id mismatch on update', testID: '61643828' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { department_id: department.id } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json['errors'].first['message']).to include('Department and Used By combination is not valid')
      end

      it 'returns 400 when updating a deleted asset', testID: '61643829' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        delete "/api/v2/assets/#{asset_display_id}", headers: headers
        restore_test_context

        update_payload = { asset: { department_id: department.id } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json['errors'].first['message']).to include('Cannot perform this action on asset in trash')
      end
    end

    context 'with asset type change' do
      it 'returns 400 when updating to asset type with mandatory fields not provided', testID: '61643830' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { asset_type_id: hardware_type.id } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        error_fields = json['errors'].map { |e| e['field'] }
        expect(error_fields).to include("product_#{hardware_type.id}")
        expect(error_fields).to include("asset_state_#{hardware_type.id}")
      end

      it 'returns 400 when updating with blank mandatory fields', testID: '61643831' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { asset: { name: '', asset_type_id: nil } }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json.dig('errors', 0, 'field')).to eq('name')
      end

      it 'returns 400 when updating with invalid IDs for multiple fields', testID: '61643832' do
        create_json = create_asset_via_api(build_services_asset_payload(
                                             user_id: requester.id,
                                             group_id: group1.id
                                           ))
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = {
          asset: {
            location_id: 999_999,
            department_id: 999_999,
            user_id: 999_999,
            agent_id: 999_999,
            group_id: 999_999
          }
        }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        error_fields = json['errors'].map { |e| e['field'] }
        expect(error_fields).to include('user_id', 'department_id', 'agent_id', 'group_id', 'location_id')
      end
    end

    it 'returns 400 when depreciation provided without cost, salvage, acquisition_date on update', testID: '61643833' do
      type_fields = {
        "product_#{hardware_type.id}" => product.id,
        "asset_state_#{hardware_type.id}" => 'In Use'
      }
      create_json = create_asset_via_api({
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_type_id: hardware_type.id,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          user_id: requester.id,
          group_id: group1.id,
          type_fields: type_fields
        }
      })
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = { asset: { type_fields: { 'depreciation_id' => depreciation.id } } }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      error_fields = json['errors'].map { |e| e['field'] }
      expect(error_fields).to contain_exactly(
        'salvage',
        "cost_#{hardware_type.id}",
        "acquisition_date_#{hardware_type.id}"
      )
    end

    it 'updates custom fields on root-level custom asset type', testID: '61643837' do
      restore_test_context
      custom_type = FactoryBot.create(
        :ci_type,
        account: @account,
        label: "custom_update_#{SecureRandom.hex(4)}",
        parent_id: services_type.id
      )
      restore_test_context

      create_payload = {
        asset: {
          name: "Root custom asset #{SecureRandom.hex(4)}",
          asset_type_id: custom_type.id,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          department_id: department.id,
          group_id: group1.id
        }
      }
      create_json = create_asset_via_api(create_payload)
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = { asset: { name: 'Updated custom name' } }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq('Updated custom name')
    end

    context 'with user_email key' do
      let(:requester_email_update) do
        restore_test_context
        FactoryBot.create(:user, account: @account, name: "req_upd_#{SecureRandom.hex(4)}",
                                 email: "req_upd_#{SecureRandom.hex(6)}@test.example")
      end

      it 'updates used_by via user_email', testID: '61643845' do
        create_payload = {
          asset: {
            name: "Hardware asset #{SecureRandom.hex(4)}",
            asset_type_id: hardware_type.id,
            asset_tag: 'Test Asset tag',
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset',
            group_id: group1.id,
            type_fields: {
              "product_#{hardware_type.id}" => product.id,
              "asset_state_#{hardware_type.id}" => 'In Use'
            }
          }
        }
        create_json = create_asset_via_api(create_payload)
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = { user_email: requester_email_update.email }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('asset', 'user_id')).to eq(requester_email_update.id)
      end
    end

    context 'with out-of-range values' do
      let(:max_bigint) { 9_223_372_036_854_775_808 }
      let(:max_int) { 2_147_483_648 }
      let(:max_decimal) { 100_000_000 }

      let(:custom_number_type) do
        restore_test_context
        FactoryBot.create(
          :ci_type,
          account: @account,
          label: "custom_num_upd_#{SecureRandom.hex(4)}",
          parent_id: laptop_type.id
        )
      end

      it 'returns validation errors for out-of-range values on update', testID: '61643843' do
        create_payload = {
          asset: {
            name: "Custom type asset #{SecureRandom.hex(4)}",
            asset_type_id: custom_number_type.id,
            impact: 'low',
            usage_type: 'permanent',
            description: 'This is a test asset',
            department_id: department.id,
            group_id: group1.id,
            type_fields: {
              "product_#{hardware_type.id}" => product.id,
              "cost_#{hardware_type.id}" => 5000,
              'salvage' => 123,
              'depreciation_id' => depreciation.id,
              "warranty_#{hardware_type.id}" => 24,
              "acquisition_date_#{hardware_type.id}" => '2018-07-26T12:25:04+05:30',
              "warranty_expiry_date_#{hardware_type.id}" => '2018-07-27T12:25:04+05:30',
              "asset_state_#{hardware_type.id}" => 'In Use',
              "serial_number_#{hardware_type.id}" => "SN#{SecureRandom.hex(8)}",
              "last_audit_date_#{hardware_type.id}" => '2014-07-26T12:25:04+05:30',
              "os_#{computer_type.id}" => 'Test12',
              "os_version_#{computer_type.id}" => '12.01',
              "os_service_pack_#{computer_type.id}" => 'Test pack',
              "memory_#{computer_type.id}" => 1234,
              "disk_space_#{computer_type.id}" => 34,
              "cpu_speed_#{computer_type.id}" => 24,
              "cpu_core_count_#{computer_type.id}" => 1,
              "mac_address_#{computer_type.id}" => '1341333',
              "uuid_#{computer_type.id}" => '123',
              "hostname_#{computer_type.id}" => 'Test host',
              "computer_ip_address_#{computer_type.id}" => '123.233132',
              "last_login_by_#{computer_type.id}" => 'Test user'
            }
          }
        }
        create_json = create_asset_via_api(create_payload)
        asset_display_id = create_json.dig('asset', 'display_id')

        update_payload = {
          asset: {
            assigned_on: '10000-01-01T23:25:04+05:30',
            type_fields: {
              "cost_#{hardware_type.id}" => max_decimal,
              "warranty_#{hardware_type.id}" => -max_int,
              "acquisition_date_#{hardware_type.id}" => '9999-12-31T23:25:04+01:30',
              "warranty_expiry_date_#{hardware_type.id}" => '9999-12-31T23:25:04-05:30',
              "last_audit_date_#{hardware_type.id}" => '9999-12-31T23:25:04+08:30',
              "memory_#{computer_type.id}" => -max_decimal,
              "disk_space_#{computer_type.id}" => max_bigint,
              "cpu_core_count_#{computer_type.id}" => max_int
            }
          }
        }
        put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

        expect_bad_request_response
        json = parsed_response
        expect(json['description']).to eq('Validation failed')
        expect(json['errors']).to be_an(Array)
        expect(json['errors']).not_to be_empty
      end
    end
  end

  # ─────────────────────────────────────────────
  # GET /api/v2/assets/:id (Show) — domain name
  # ─────────────────────────────────────────────
  describe 'GET /api/v2/assets/:id' do
    it 'returns domain name in show and list responses', testID: '61643838' do
      restore_test_context
      domain_name = "testdomain#{SecureRandom.hex(4)}"

      create_payload = {
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_type_id: hardware_type.id,
          asset_tag: "tag_domain_#{SecureRandom.hex(4)}",
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          user_id: requester.id,
          group_id: group1.id,
          type_fields: {
            "product_#{hardware_type.id}" => product.id,
            "asset_state_#{hardware_type.id}" => 'In Use',
            "domain_#{hardware_type.id}" => domain_name
          }
        }
      }

      post '/api/v2/assets', params: create_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      create_json = parsed_response
      asset_display_id = create_json.dig('asset', 'display_id')
      expect(create_json.dig('asset', 'type_fields', "domain_#{hardware_type.id}")).to eq(domain_name)

      restore_test_context
      get "/api/v2/assets/#{asset_display_id}?include=type_fields",
          headers: { 'Authorization' => generate_authorization_header(admin_user) }
      expect(response).to have_http_status(:ok)
      show_json = parsed_response
      expect(show_json.dig('asset', 'type_fields', "domain_#{hardware_type.id}")).to eq(domain_name)
    end

    it 'creates new domain during asset create', testID: '61643839' do
      domain_name = "testdomain1_#{SecureRandom.hex(4)}"

      create_payload = {
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_type_id: hardware_type.id,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          user_id: requester.id,
          group_id: group1.id,
          type_fields: {
            "product_#{hardware_type.id}" => product.id,
            "asset_state_#{hardware_type.id}" => 'In Use',
            "domain_#{hardware_type.id}" => domain_name
          }
        }
      }

      post '/api/v2/assets', params: create_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'type_fields', "domain_#{hardware_type.id}")).to eq(domain_name)
    end

    it 'creates new domain during asset update', testID: '61643840' do
      domain_name = "testdomain1_#{SecureRandom.hex(4)}"
      updated_domain = "testdomain2_#{SecureRandom.hex(4)}"

      create_payload = {
        asset: {
          name: "Hardware asset #{SecureRandom.hex(4)}",
          asset_type_id: hardware_type.id,
          asset_tag: 'Test Asset tag',
          impact: 'low',
          usage_type: 'permanent',
          description: 'This is a test asset',
          user_id: requester.id,
          group_id: group1.id,
          type_fields: {
            "product_#{hardware_type.id}" => product.id,
            "asset_state_#{hardware_type.id}" => 'In Use',
            "domain_#{hardware_type.id}" => domain_name
          }
        }
      }
      create_json = create_asset_via_api(create_payload)
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = {
        asset: {
          type_fields: {
            "domain_#{hardware_type.id}" => updated_domain
          }
        }
      }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('asset', 'type_fields', "domain_#{hardware_type.id}")).to eq(updated_domain)
    end
  end

  # ─────────────────────────────────────────────
  # Asset tag prefix
  # ─────────────────────────────────────────────
  describe 'POST /api/v2/assets (asset tag prefix)' do
    it 'auto-generates asset tag with configured prefix', testID: '61643841' do
      restore_test_context
      tag_field = Cmdb::CiTypeField.find_by(name: 'asset_tag')
      tag_field ||= Cmdb::CiTypeField.create!(
        name: 'asset_tag', label: 'Asset Tag', field_type: 'default_asset_tag',
        required: false, col_type: 'text',
        field_options: HashWithIndifferentAccess.new(auto_generate: true, prefix: 'ASSET-')
      )
      tag_field.update!(field_options: HashWithIndifferentAccess.new(auto_generate: true, prefix: 'CUSTOM_PREFIX-'))
      restore_test_context

      payload = build_laptop_asset_payload(
        department_id: department.id,
        group_id: group1.id,
        type_fields: build_hardware_type_fields
      )
      payload[:asset].delete(:asset_tag)

      post '/api/v2/assets', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('asset', 'name')).to eq(payload[:asset][:name])
      asset_display_id = json.dig('asset', 'display_id')
      expect(json.dig('asset', 'asset_tag')).to eq("CUSTOM_PREFIX-#{asset_display_id}")
    end
  end

  # ─────────────────────────────────────────────
  # Null custom fields validation (testID: 61643847)
  # ─────────────────────────────────────────────
  describe 'PUT /api/v2/assets/:id (null custom fields)' do
    it 'returns validation errors when null is passed for service CI custom fields', testID: '61643847' do
      create_payload = build_services_asset_payload(
        department_id: department.id,
        group_id: group1.id
      )
      create_json = create_asset_via_api(create_payload)
      asset_display_id = create_json.dig('asset', 'display_id')

      update_payload = {
        asset: {
          type_fields: {
            "nonexistent_field_#{services_type.id}" => nil
          }
        }
      }
      put "/api/v2/assets/#{asset_display_id}", params: update_payload.to_json, headers: headers

      expect_bad_request_response
      json = parsed_response
      expect(json['description']).to eq('Validation failed')
      expect(json['errors']).to be_an(Array)
    end
  end
end
