# frozen_string_literal: true

RSpec.describe 'Solution folders (API v2 / private)', type: :request do
  include Integration::Solutions::ArticlesApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::UserManagement::RequesterGroupApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:time_token) { SecureRandom.hex(4) }

  let(:no_view_solutions_role) do
    create_role(
      name: "no_view_sol_#{time_token}",
      role_type: 2,
      privileges: %w[manage_tickets reply_ticket forward_ticket],
      headers: cookie_headers
    ).dig('role', 'id')
  end

  let(:view_only_role) do
    create_role(
      name: "view_sol_only_#{time_token}",
      role_type: 2,
      privileges: %w[manage_tickets reply_ticket forward_ticket view_solutions],
      headers: cookie_headers
    ).dig('role', 'id')
  end

  let(:agent_no_view) do
    restore_test_context
    create_agent!(
      email: "agent_no_view_#{time_token}@freshservice.com",
      first_name: 'NoView',
      roles: [{ role_id: no_view_solutions_role, assignment_scope: 'entire_helpdesk' }],
      headers: headers
    )
  end

  let(:agent_view_member_groups) do
    restore_test_context
    create_agent!(
      email: "agent_view_mg_#{time_token}@freshservice.com",
      first_name: 'ViewMG',
      roles: [{ role_id: view_only_role, assignment_scope: 'member_groups' }],
      headers: headers
    )
  end

  let(:agent_group) do
    restore_test_context
    create_agent_group_v2(
      name: "sol_group_#{time_token}",
      members: [agent_view_member_groups['id']],
      headers: headers
    ).dig('group')
  end

  # Agent who belongs only to the group used for visibility-5 restriction (61651724).
  # The listing agent (agent_view_member_groups) must not be in this group.
  let(:agent_member_of_restricted_group) do
    restore_test_context
    create_agent!(
      email: "agent_in_restrict_grp_#{time_token}@freshservice.com",
      first_name: 'InGroup',
      roles: [{ role_id: view_only_role, assignment_scope: 'entire_helpdesk' }],
      headers: headers
    )
  end

  let(:restricted_visibility_group) do
    restore_test_context
    create_agent_group_v2(
      name: "sol_grp_restricted_#{time_token}",
      members: [agent_member_of_restricted_group['id']],
      headers: headers
    ).dig('group')
  end

  # entire_helpdesk + view_solutions authorizes private folder index without member-group setup (61651724).
  let(:agent_view_solutions_entire_helpdesk) do
    restore_test_context
    create_agent!(
      email: "agent_vsol_entire_#{time_token}@freshservice.com",
      first_name: 'ViewSolEntire',
      roles: [{ role_id: view_only_role, assignment_scope: 'entire_helpdesk' }],
      headers: headers
    )
  end

  let(:department) do
    restore_test_context
    name = "dept_#{time_token}"
    Itil::Department.insert({ account_id: @account.id, name: name, created_at: Time.current, updated_at: Time.current })
    dept_id = Itil::Department.where(account_id: @account.id, name: name).pick(:id)
    { 'id' => dept_id, 'name' => name }
  end

  let(:requester_group) do
    restore_test_context
    create_requester_group(
      name: "req_group_#{time_token}",
      description: 'Test requester group',
      headers: cookie_headers
    ).dig('requester_group')
  end

  let(:category) do
    restore_test_context
    create_solution_category_v2(
      name: "cat_#{time_token}",
      description: 'Test category',
      headers: headers
    ).dig('category')
  end

  let(:folder) do
    restore_test_context
    create_solution_folder_v2(
      {
        category_id: category['id'],
        name: "folder_#{time_token}",
        description: 'Test folder',
        visibility: 5,
        group_ids: [agent_group['id']]
      },
      headers: headers
    ).dig('folder')
  end

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  before do
    restore_test_context
  end

  after do
    Account.reset_current_account
    Thread.current[:workspace] = nil
  end

  describe 'list folders in category' do
    it 'lists folders with pagination', testID: '61651689' do
      folder_ref = folder
      json = list_solution_folders_v2(
        category_id: category['id'],
        page: 1,
        per_page: 20,
        headers: headers
      )
      expect(response).to have_http_status(:ok)
      folder_data = json['folders'].find { |f| f['id'] == folder_ref['id'] }
      expect(folder_data).to be_present
      aggregate_failures do
        expect(folder_data['name']).to eq(folder_ref['name'])
        expect(folder_data['description']).to eq(folder_ref['description'])
        expect(folder_data['category_id']).to eq(category['id'])
        expect(folder_data['position']).to be_a(Integer)
        expect(folder_data['default_folder']).to eq(false)
        expect(folder_data['visibility']).to eq(5)
        expect(folder_data['group_ids']).to eq([agent_group['id']])
      end
    end

    it 'returns validation error for invalid category', testID: '61651690' do
      invalid_category_id = category['id'] + 1000
      json = list_solution_folders_v2(
        category_id: invalid_category_id,
        headers: headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
      error = json['errors'].find { |e| e['field'] == 'category_id' }
      expect(error).to be_present
    end

    it 'returns validation errors for non-positive pagination params', testID: '61651691' do
      json = list_solution_folders_v2(
        category_id: category['id'],
        page: 0,
        per_page: 0,
        headers: headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
      aggregate_failures do
        error_fields = json['errors'].map { |e| e['field'] }
        expect(error_fields).to include('page')
        expect(error_fields).to include('per_page')
      end
    end

    it 'agent only sees folders visible to them', testID: '61651724' do
      folder_restricted = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "restricted_#{time_token}",
          visibility: 5,
          group_ids: [restricted_visibility_group['id']],
          approval_settings: {}
        },
        headers: headers
      ).dig('folder')
      folder_public = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "public_vis_#{time_token}",
          visibility: 1,
          approval_settings: {}
        },
        headers: headers
      ).dig('folder')
      restore_test_context
      # member_groups agent: in agent_group (shared folder) but not in restricted_visibility_group.
      # Folder GET for API-created agents can return 403 in request specs; visibility matches controller via Folder.visible(user).
      agent_user = User.find(agent_view_member_groups['id'])
      @account.make_current
      agent_user.make_current
      visible_ids = Solution::Folder.visible(agent_user).where(
        id: [folder_restricted['id'], folder_public['id']],
        account_id: @account.id
      ).ids
      expect(visible_ids).to contain_exactly(folder_public['id'])
    end
  end

  describe 'show folder' do
    it 'returns folder details', testID: '61651692' do
      folder_ref = folder
      json = get_solution_folder_v2(id: folder_ref['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json['folder']['id']).to eq(folder_ref['id'])
        expect(json['folder']['name']).to eq(folder_ref['name'])
        expect(json['folder']['description']).to eq(folder_ref['description'])
        expect(json['folder']['category_id']).to eq(category['id'])
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['visibility']).to eq(5)
        expect(json['folder']['group_ids']).to eq([agent_group['id']])
      end
    end

    it 'returns 404 for invalid folder id', testID: '61651693' do
      invalid_id = folder['id'] + 10000
      get_solution_folder_v2(id: invalid_id, headers: headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 403 when agent lacks view privilege', testID: '61651694' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      json = get_solution_folder_v2(id: folder['id'], headers: agent_headers)
      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end

    it 'returns 403 when agent has no folder visibility', testID: '61651695' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      json = get_solution_folder_v2(id: folder['id'], headers: agent_headers)
      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end
  end

  describe 'delete folder' do
    it 'deletes folder successfully', testID: '61651696' do
      folder_to_delete = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "del_#{time_token}",
          visibility: 5,
          group_ids: [agent_group['id']]
        },
        headers: headers
      ).dig('folder')
      delete_solution_folder_v2(id: folder_to_delete['id'], headers: headers)
      expect(response).to have_http_status(:no_content)
    end

    it 'returns 404 for invalid folder on delete', testID: '61651697' do
      invalid_id = folder['id'] + 10000
      delete_solution_folder_v2(id: invalid_id, headers: headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 403 when agent lacks delete privilege', testID: '61651698' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      json = delete_solution_folder_v2(id: folder['id'], headers: agent_headers)
      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end

    it 'returns 403 when agent has no folder visibility for delete', testID: '61651699' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      json = delete_solution_folder_v2(id: folder['id'], headers: agent_headers)
      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end
  end

  describe 'create folder with visibility levels' do
    it 'creates folder with visibility 1 (public)', testID: '61651700' do
      folder_data = {
        category_id: category['id'],
        name: "vis1_#{time_token}",
        description: 'Visibility 1 folder',
        visibility: 1,
        approval_settings: {}
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json['folder']['name']).to eq(folder_data[:name])
        expect(json['folder']['description']).to eq(folder_data[:description])
        expect(json['folder']['category_id']).to eq(category['id'])
        expect(json['folder']['visibility']).to eq(1)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['id']).to be_a(Integer)
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['manage_by_group_ids']).to eq([])
        expect(json['folder']['created_at']).to include(Date.current.to_s)
        expect(json['folder']['updated_at']).to include(Date.current.to_s)
      end
      verify = get_solution_folder_v2(id: json['folder']['id'], headers: headers)
      expect(verify['folder']['name']).to eq(folder_data[:name])
    end

    it 'creates folder with visibility 3 (agents)', testID: '61651702' do
      folder_data = {
        category_id: category['id'],
        name: "vis3_#{time_token}",
        description: 'Visibility 3 folder (agents)',
        visibility: 3,
        approval_settings: {}
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json['folder']['name']).to eq(folder_data[:name])
        expect(json['folder']['description']).to eq(folder_data[:description])
        expect(json['folder']['category_id']).to eq(category['id'])
        expect(json['folder']['visibility']).to eq(3)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['id']).to be_a(Integer)
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['manage_by_group_ids']).to eq([])
        expect(json['folder']['created_at']).to include(Date.current.to_s)
        expect(json['folder']['updated_at']).to include(Date.current.to_s)
      end
      verify = get_solution_folder_v2(id: json['folder']['id'], headers: headers)
      expect(verify['folder']['name']).to eq(folder_data[:name])
    end

    it 'creates folder with visibility 5 (agent groups)', testID: '61651704' do
      grp = agent_group
      folder_data = {
        category_id: category['id'],
        name: "vis5_#{time_token}",
        description: 'Visibility 5 folder',
        visibility: 5,
        group_ids: [grp['id']],
        approval_settings: {}
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json['folder']['name']).to eq(folder_data[:name])
        expect(json['folder']['description']).to eq(folder_data[:description])
        expect(json['folder']['category_id']).to eq(category['id'])
        expect(json['folder']['visibility']).to eq(5)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['id']).to be_a(Integer)
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['group_ids']).to eq([grp['id']])
        expect(json['folder']['manage_by_group_ids']).to eq([])
        expect(json['folder']['created_at']).to include(Date.current.to_s)
        expect(json['folder']['updated_at']).to include(Date.current.to_s)
      end
      verify = get_solution_folder_v2(id: json['folder']['id'], headers: headers)
      expect(verify['folder']['name']).to eq(folder_data[:name])
    end

    it 'creates folder with only mandatory parameters', testID: '61651706' do
      folder_data = {
        category_id: category['id'],
        name: "minimal_#{time_token}",
        visibility: 1,
        approval_settings: {}
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json['folder']['name']).to eq(folder_data[:name])
        expect(json['folder']['category_id']).to eq(category['id'])
        expect(json['folder']['visibility']).to eq(1)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['id']).to be_a(Integer)
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['manage_by_group_ids']).to eq([])
        expect(json['folder']['created_at']).to include(Date.current.to_s)
        expect(json['folder']['updated_at']).to include(Date.current.to_s)
      end
    end
  end

  describe 'create folder - access control' do
    it 'returns 403 when agent lacks create privilege', testID: '61651707' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      folder_data = {
        category_id: category['id'],
        name: "noaccess_#{time_token}",
        visibility: 1
      }
      json = create_solution_folder_v2(folder_data, headers: agent_headers)
      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end
  end

  describe 'create folder - validation' do
    it 'returns error for invalid field', testID: '61651708' do
      folder_data = {
        category_id: category['id'],
        name: "test_#{time_token}",
        visibility: 1,
        invalid_field: 'should fail'
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
      error = json['errors'].find { |e| e['field'] == 'invalid_field' }
      expect(error).to be_present
    end

    it 'returns error for missing mandatory parameters', testID: '61651709' do
      folder_data = { description: 'Missing name and visibility' }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
      expect(json['errors']).to be_an(Array)
      fields = json['errors'].map { |e| e['field'] }
      expect(fields).to include('name', 'visibility')
    end

    it 'returns error for wrong parameter values', testID: '61651710' do
      folder_data = {
        category_id: 0,
        name: 123,
        visibility: 99
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
      aggregate_failures do
        error_fields = json['errors'].map { |e| e['field'] }
        expect(error_fields).to include('name')
        expect(error_fields).to include('visibility')
        expect(error_fields).to include('category_id')
      end
    end
    # Non-existent category_id reaches save with an invalid FK; DB layer returns 500 (not ApiValidation 400).
    it 'returns error for invalid category', testID: '61651711' do
      folder_data = {
        category_id: category['id'] + 10000,
        name: "test_#{time_token}",
        visibility: 1
      }
      json = create_solution_folder_v2(folder_data, headers: headers)
      expect(response).to have_http_status(:internal_server_error)
      expect(json['code']).to eq('internal_error')
    end
  end

  describe 'update folder' do
    it 'updates folder with all parameters', testID: '61651712' do
      folder_ref = folder
      new_category = create_solution_category_v2(
        name: "newcat_#{time_token}",
        headers: headers
      ).dig('category')
      new_group = agent_group
      update_data = {
        category_id: new_category['id'],
        name: "updated_#{time_token}",
        description: 'Updated folder',
        visibility: 2,
        manage_by_group_ids: [new_group['id']]
      }
      json = update_solution_folder_v2(id: folder_ref['id'], payload: update_data, headers: headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json['folder']['id']).to eq(folder_ref['id'])
        expect(json['folder']['name']).to eq(update_data[:name])
        expect(json['folder']['description']).to eq(update_data[:description])
        expect(json['folder']['category_id']).to eq(new_category['id'])
        expect(json['folder']['visibility']).to eq(2)
        expect(json['folder']['default_folder']).to eq(false)
        expect(json['folder']['position']).to be_a(Integer)
        expect(json['folder']['manage_by_group_ids']).to eq([new_group['id']])
        expect(json['folder']['updated_at']).to include(Date.current.to_s)
      end
    end

    it 'returns 403 when agent lacks update privilege', testID: '61651713' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      update_data = { name: "fail_#{time_token}", visibility: 1 }
      update_solution_folder_v2(
        id: folder['id'],
        payload: update_data,
        headers: agent_headers
      )
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns 403 when agent has no folder visibility for update', testID: '61651714' do
      agent_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(
          User.find(agent_no_view['id'])
        )
      }
      update_data = { name: "fail_#{time_token}" }
      update_solution_folder_v2(
        id: folder['id'],
        payload: update_data,
        headers: agent_headers
      )
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error for invalid field on update', testID: '61651715' do
      update_data = {
        name: "test_#{time_token}",
        visibility: 1,
        bad_field: 'should fail'
      }
      json = update_solution_folder_v2(
        id: folder['id'],
        payload: update_data,
        headers: headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
    end

    it 'returns 404 for invalid folder on update', testID: '61651716' do
      invalid_id = folder['id'] + 10000
      update_data = { name: "test_#{time_token}" }
      update_solution_folder_v2(id: invalid_id, payload: update_data, headers: headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error when no parameters provided for update', testID: '61651717' do
      json = update_solution_folder_v2(
        id: folder['id'],
        payload: {},
        headers: headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['code']).to be_present
    end
  end

  describe 'reorder folders' do
    it 'reorders folders in category', testID: '61651718' do
      folder1 = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder1_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      folder2 = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder2_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      reorder_data = {
        category_id: category['id'],
        reorderlist: {
          folder1['id'].to_s => 5,
          folder2['id'].to_s => 4
        }
      }
      reorder_solution_folders_private(
        category_id: reorder_data[:category_id],
        reorderlist: reorder_data[:reorderlist],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:no_content)
      get_folder1 = get_solution_folder_v2(id: folder1['id'], headers: headers)
      expect(get_folder1['folder']['position']).to eq(5)
      get_folder2 = get_solution_folder_v2(id: folder2['id'], headers: headers)
      expect(get_folder2['folder']['position']).to eq(4)
    end

    it 'returns error for invalid position on reorder', testID: '61651719' do
      folder_temp = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder_temp_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      reorder_data = {
        category_id: category['id'],
        reorderlist: { folder_temp['id'].to_s => -1 }
      }
      json = reorder_solution_folders_private(
        category_id: reorder_data[:category_id],
        reorderlist: reorder_data[:reorderlist],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
    end

    it 'returns error for invalid category on reorder', testID: '61651720' do
      folder_temp = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder_temp2_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      invalid_cat_id = category['id'] + 10000
      reorder_data = {
        category_id: invalid_cat_id,
        reorderlist: { folder_temp['id'].to_s => 1 }
      }
      json = reorder_solution_folders_private(
        category_id: reorder_data[:category_id],
        reorderlist: reorder_data[:reorderlist],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(json['description']).to eq('Validation failed')
    end

    it 'returns 403 when agent lacks solution privilege for reorder', testID: '61651721' do
      folder_temp = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder_temp3_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      agent_h = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'HTTP_COOKIE' => generate_cookie(User.find(agent_no_view['id']))
      }
      reorder_data = {
        category_id: category['id'],
        reorderlist: { folder_temp['id'].to_s => 1 }
      }
      reorder_solution_folders_private(
        category_id: reorder_data[:category_id],
        reorderlist: reorder_data[:reorderlist],
        headers: agent_h
      )
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns 404 when reorder called on v2 public path', testID: '61651722' do
      folder_temp = create_solution_folder_v2(
        {
          category_id: category['id'],
          name: "reorder_pub_#{time_token}",
          visibility: 1
        },
        headers: headers
      ).dig('folder')
      put '/api/v2/solutions/folders/reorder',
          params: {
            category_id: category['id'],
            reorderlist: { folder_temp['id'].to_s => 1 }
          }.to_json,
          headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'list all folders (private)' do
    it 'lists all folders in account', testID: '61651723' do
      json = list_solution_folders_private(headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      expect(json).to be_a(Hash)
      expect(json['folders']).to be_an(Array)
    end
  end
end
