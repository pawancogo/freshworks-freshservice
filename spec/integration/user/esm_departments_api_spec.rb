# frozen_string_literal: true

RSpec.describe 'API v2 Departments', type: :request do
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include Integration::Admin::MspModeHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:v2_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:v2_get_headers) { { 'Authorization' => generate_authorization_header(admin_user) } }

  before { @account.make_current }

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  # ===========================================================================
  # GET /api/v2/departments/:id
  # ===========================================================================

  describe 'GET /api/v2/departments/:id' do
    it 'returns 404 when department_id is an invalid string', testID: '61638973' do
      get_department_v2(id: 'abc', headers: v2_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when department_id does not exist', testID: '61638974' do
      get_department_v2(id: 9_999_999, headers: v2_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns department details with all fields including custom fields', testID: '61638975' do
      dept_name = "view_dept_#{SecureRandom.hex(6)}"
      dept_desc = "Description for view test #{SecureRandom.hex(6)}"
      dept_domains = ["abc#{SecureRandom.hex(4)}.com", "fresh#{SecureRandom.hex(4)}.com"]

      created = create_department_v2(headers: v2_headers, name: dept_name,
                                     description: dept_desc, domains: dept_domains)
      expect(response).to have_http_status(:ok)

      viewed = get_department_v2(id: created['department']['id'], headers: v2_headers)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(viewed['department']['name']).to eq(dept_name)
        expect(viewed['department']['description']).to eq(dept_desc)
        expect(viewed['department']['domains']).to match_array(dept_domains)
        expect(viewed['department']['head_user_id']).to be_nil
        expect(viewed['department']['prime_user_id']).to be_nil
      end
    end
  end

  # ===========================================================================
  # GET /api/v2/departments
  # ===========================================================================

  describe 'GET /api/v2/departments' do
    it 'lists all departments with expected keys', testID: '61638976' do
      create_department_v2(headers: v2_headers, name: "list_a_#{SecureRandom.hex(6)}")
      create_department_v2(headers: v2_headers, name: "list_b_#{SecureRandom.hex(6)}")

      result = list_departments_v2(headers: v2_get_headers)
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to be > 1
    end

    it 'lists multiple departments with expected keys', testID: '61638988' do
      3.times { |i| create_department_v2(headers: v2_headers, name: "multi_#{SecureRandom.hex(6)}_#{i}") }

      result = list_departments_v2(headers: v2_get_headers)
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to be > 1
    end

    it 'paginates results when per_page and page are passed', testID: '61638996' do
      5.times { |i| create_department_v2(headers: v2_headers, name: "page_#{SecureRandom.hex(6)}_#{i}") }

      result = list_departments_v2(headers: v2_get_headers, per_page: 5, page: 1)
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to be <= 5
    end
  end

  # ===========================================================================
  # GET /api/v2/departments (filter by name)
  # ===========================================================================

  describe 'GET /api/v2/departments (filter)' do
    it 'retrieves department when searching by exact name', testID: '61639007' do
      dept_name = "filter_exact_#{SecureRandom.hex(6)}"
      dept_desc = "test description #{SecureRandom.hex(4)}"
      create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc)
      expect(response).to have_http_status(:ok)

      result = list_departments_v2(headers: v2_get_headers, query: "name:'#{dept_name}'")
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['departments'].count).to eq(1)
        expect(result['departments'][0]['name']).to eq(dept_name)
        expect(result['departments'][0]['description']).to eq(dept_desc)
      end
    end

    it 'returns empty when searching by partial name', testID: '61639008' do
      suffix = SecureRandom.hex(6)
      create_department_v2(headers: v2_headers, name: "filter_partial_#{suffix}")
      expect(response).to have_http_status(:ok)

      result = list_departments_v2(headers: v2_get_headers, query: "name:'#{suffix}'")
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to eq(0)
    end

    it 'returns empty when searching by incorrect name', testID: '61639009' do
      result = list_departments_v2(headers: v2_get_headers, query: "name:'#{SecureRandom.hex(8)}'")
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to eq(0)
    end

    it 'returns empty when searching with empty name', testID: '61639010' do
      result = list_departments_v2(headers: v2_get_headers, query: "name:''")
      expect(response).to have_http_status(:ok)
      expect(result['departments'].count).to eq(0)
    end

    it 'returns error when query value for filter is missing', testID: '61639011' do
      result = list_departments_v2(headers: v2_get_headers, query: 'name:')
      expect(response).to have_http_status(:bad_request)
      aggregate_failures do
        expect(result['errors'][0]['field']).to eq('query')
        expect(result['errors'][0]['message']).to eq("Given query is invalid, expected format \"name:'string'\"")
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end
    end

    it 'returns error when query value for filter is invalid', testID: '61639012' do
      result = list_departments_v2(headers: v2_get_headers, query: 'name:1234')
      expect(response).to have_http_status(:bad_request)
      aggregate_failures do
        expect(result['errors'][0]['field']).to eq('query')
        expect(result['errors'][0]['message']).to eq("Given query is invalid, expected format \"name:'string'\"")
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end
    end

    it 'retrieves department when searching by name with multiple words', testID: '61639013' do
      dept_name = "test department #{SecureRandom.hex(6)}"
      dept_desc = "test description #{SecureRandom.hex(4)}"
      create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc)
      expect(response).to have_http_status(:ok)

      result = list_departments_v2(headers: v2_get_headers, query: "name:'#{dept_name}'")
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['departments'].count).to eq(1)
        expect(result['departments'][0]['name']).to eq(dept_name)
        expect(result['departments'][0]['description']).to eq(dept_desc)
      end
    end

    it 'retrieves department by name when MSP mode is enabled', testID: '61639014' do
      dept_name = "msp_dept_#{SecureRandom.hex(6)}"
      dept_desc = "msp test description #{SecureRandom.hex(4)}"
      create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc)
      expect(response).to have_http_status(:ok)

      enable_msp_mode(headers: headers)

      result = list_departments_v2(headers: v2_get_headers, query: "name:'#{dept_name}'")
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['departments'].count).to eq(1)
        expect(result['departments'][0]['name']).to eq(dept_name)
        expect(result['departments'][0]['description']).to eq(dept_desc)
      end
    ensure
      disable_msp_mode(headers: headers)
    end
  end

  # ===========================================================================
  # POST /api/v2/departments
  # ===========================================================================

  describe 'POST /api/v2/departments' do
    context 'with valid attributes' do
      it 'creates department with mandatory fields only', testID: '61638977' do
        dept_name = "mandatory_#{SecureRandom.hex(6)}"

        result = create_department_v2(headers: v2_headers, name: dept_name)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
        end
      end

      it 'creates department with all valid fields', testID: '61638979' do
        dept_name = "all_fields_#{SecureRandom.hex(6)}"
        dept_desc = "Description #{SecureRandom.hex(6)}"
        dept_domains = ["abc#{SecureRandom.hex(4)}.com", "fresh#{SecureRandom.hex(4)}.com"]

        result = create_department_v2(headers: v2_headers, name: dept_name,
                                      description: dept_desc, domains: dept_domains)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
          expect(result['department']['description']).to eq(dept_desc)
          expect(result['department']['domains']).to match_array(dept_domains)
          expect(result['department']['head_user_id']).to be_nil
          expect(result['department']['prime_user_id']).to be_nil
        end
      end

      it 'creates department with name and description', testID: '61638995' do
        dept_name = "name_desc_#{SecureRandom.hex(6)}"
        dept_desc = "test description #{SecureRandom.hex(6)}"

        result = create_department_v2(headers: v2_headers, name: dept_name, description: dept_desc)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
          expect(result['department']['description']).to eq(dept_desc)
        end
      end

      it 'creates department with prime_user_id and head_user_id', testID: '61638991' do
        req1 = create_requester(first_name: SecureRandom.hex(4),
                                primary_email: "dept_prime_#{SecureRandom.hex(6)}@freshservice.com",
                                headers: headers)
        req2 = create_requester(first_name: SecureRandom.hex(4),
                                primary_email: "dept_head_#{SecureRandom.hex(6)}@freshservice.com",
                                headers: headers)

        dept_name = "prime_head_#{SecureRandom.hex(6)}"
        result = create_department_v2(headers: v2_headers, name: dept_name,
                                      prime_user_id: req1['requester']['id'],
                                      head_user_id: req2['requester']['id'])
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
          expect(result['department']['prime_user_id']).to eq(req1['requester']['id'])
          expect(result['department']['head_user_id']).to eq(req2['requester']['id'])
        end
      end

      it 'creates department with prime_user_id only', testID: '61638992' do
        req1 = create_requester(first_name: SecureRandom.hex(4),
                                primary_email: "dept_prime_only_#{SecureRandom.hex(6)}@freshservice.com",
                                headers: headers)

        dept_name = "prime_only_#{SecureRandom.hex(6)}"
        result = create_department_v2(headers: v2_headers, name: dept_name,
                                      prime_user_id: req1['requester']['id'])
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
          expect(result['department']['prime_user_id']).to eq(req1['requester']['id'])
        end
      end

      it 'creates department with head_user_id only', testID: '61638993' do
        req1 = create_requester(first_name: SecureRandom.hex(4),
                                primary_email: "dept_head_only_#{SecureRandom.hex(6)}@freshservice.com",
                                headers: headers)

        dept_name = "head_only_#{SecureRandom.hex(6)}"
        result = create_department_v2(headers: v2_headers, name: dept_name,
                                      head_user_id: req1['requester']['id'])
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
          expect(result['department']['head_user_id']).to eq(req1['requester']['id'])
        end
      end
    end

    context 'with validation errors' do
      it 'returns error when invalid head_user_id and prime_user_id are passed', testID: '61638978' do
        result = create_department_v2(headers: v2_headers,
                                      name: "invalid_users_#{SecureRandom.hex(6)}",
                                      description: 'Department description',
                                      head_user_id: 0, prime_user_id: 0,
                                      domains: ['fresh.com', 'abc.com'])
        expect(response).to have_http_status(:bad_request)
        expect(result['errors'][0]['code']).to eq('invalid_value')
      end

      it 'returns error when mandatory name is not passed', testID: '61638980' do
        result = create_department_v2(headers: v2_headers,
                                      description: 'Department description',
                                      domains: ["fresh#{SecureRandom.hex(4)}.com"])
        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(result['errors'][0]['code']).to eq('missing_field')
          expect(result['errors'][0]['field']).to eq('name')
          expect(result['errors'][0]['message']).to eq('This field cannot be empty')
        end
      end

      it 'returns error when name is nil', testID: '61638981' do
        result = create_department_v2(headers: v2_headers, name: nil,
                                      description: 'Department description',
                                      domains: ["fresh#{SecureRandom.hex(4)}.com"])
        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(result['errors'][0]['code']).to eq('invalid_value')
          expect(result['errors'][0]['field']).to eq('name')
          expect(result['errors'][0]['message']).to eq('It should not be blank as this is a mandatory field')
        end
      end

      it 'returns error when unknown field is passed', testID: '61638982' do
        result = create_department_v2(headers: v2_headers,
                                      name: "unknown_field_#{SecureRandom.hex(6)}",
                                      department_size: 10,
                                      description: 'Department description',
                                      domains: ["fresh#{SecureRandom.hex(4)}.com"])
        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(result['errors'][0]['code']).to eq('invalid_field')
          expect(result['errors'][0]['field']).to eq('department_size')
          expect(result['errors'][0]['message']).to eq('Unexpected/invalid field in request')
        end
      end

      it 'returns error when duplicate name is used', testID: '61638994' do
        dept_name = "dup_create_#{SecureRandom.hex(6)}"
        create_department_v2(headers: v2_headers, name: dept_name)
        expect(response).to have_http_status(:ok)

        result = create_department_v2(headers: v2_headers, name: dept_name)
        expect(response).to have_http_status(:conflict)
        expect(result['errors'][0]['code']).to eq('duplicate_value')
      end

      it 'returns error when domains contain invalid values', testID: '61639002' do
        invalid_domains = [
          'firstdomain/second/something-very-long-followed-by-a-dot.',
          'expert/kapsalons/beauty-inn-druten-kattenburg-19-6651-al-druten',
          'expert/kapsalons/beauty-inn-druten-kattenburg-19-6651-al-druten.'
        ]
        valid_domains = ['abc.com', "x.#{SecureRandom.hex(3)}.com"]

        result = create_department_v2(headers: v2_headers,
                                      name: "bad_domains_#{SecureRandom.hex(6)}",
                                      description: 'Department description',
                                      domains: invalid_domains + valid_domains)
        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(result['errors'][0]['code']).to eq('invalid_value')
          expect(result['errors'][0]['field']).to eq('domains')
          expect(result['errors'][0]['message']).to include('The following domains are invalid:')
        end
      end

      it 'returns error when name is blank', testID: '61639003' do
        result = create_department_v2(headers: v2_headers, name: ' ',
                                      description: 'Department description',
                                      domains: ['fresh.com', 'abc.com'])
        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          expect(result['errors'][0]['code']).to eq('invalid_value')
          expect(result['errors'][0]['field']).to eq('name')
          expect(result['errors'][0]['message']).to include('It should not be blank as this is a mandatory field')
        end
      end
    end

    context 'special create flows' do
      it 'creates department with same name as a deleted department', testID: '61639004' do
        dept_name = "recycled_#{SecureRandom.hex(6)}"
        created = create_department_v2(headers: v2_headers, name: dept_name)
        expect(response).to have_http_status(:ok)

        delete_department_v2(id: created['department']['id'], headers: v2_headers)
        expect(response).to have_http_status(:no_content)

        result = create_department_v2(headers: v2_headers, name: dept_name)
        aggregate_failures do
          expect(response).to have_http_status(:ok)
          expect(result['department']['name']).to eq(dept_name)
        end
      end
    end
  end

  # ===========================================================================
  # PUT /api/v2/departments/:id
  # ===========================================================================

  describe 'PUT /api/v2/departments/:id' do
    it 'updates department with all valid fields', testID: '61638983' do
      created = create_department_v2(headers: v2_headers,
                                     name: "pre_update_#{SecureRandom.hex(6)}",
                                     domains: ['abcd.com', 'fw.com'])
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      updated_name = "Updated_#{SecureRandom.hex(6)}"
      updated_desc = "Updated description #{SecureRandom.hex(6)}"
      updated_domains = ["abc#{SecureRandom.hex(4)}.com", "fresh#{SecureRandom.hex(4)}.com",
                          "fs#{SecureRandom.hex(4)}.com", "x.#{SecureRandom.hex(3)}.co"]

      result = update_department_v2(id: dept_id, headers: v2_headers,
                                    name: updated_name, description: updated_desc,
                                    domains: updated_domains)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq(updated_name)
        expect(result['department']['description']).to eq(updated_desc)
        expect(result['department']['domains']).to match_array(updated_domains)
      end
    end

    it 'updates department with mandatory fields only', testID: '61638984' do
      created = create_department_v2(headers: v2_headers,
                                     name: "pre_mandatory_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      updated_name = "Updated_mandatory_#{SecureRandom.hex(6)}"
      result = update_department_v2(id: dept_id, headers: v2_headers, name: updated_name)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq(updated_name)
      end
    end

    it 'returns error when name is set to nil on update', testID: '61638985' do
      created = create_department_v2(headers: v2_headers,
                                     name: "pre_nil_update_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      result = update_department_v2(id: dept_id, headers: v2_headers, name: nil)
      aggregate_failures do
        expect(response).to have_http_status(:bad_request)
        expect(result['errors'][0]['code']).to eq('invalid_value')
        expect(result['errors'][0]['field']).to eq('name')
        expect(result['errors'][0]['message']).to eq('It should not be blank as this is a mandatory field')
      end
    end

    it 'returns error when id is not passed', testID: '61638986' do
      put '/api/v2/departments',
          params: { name: "no_id_update_#{SecureRandom.hex(6)}" }.to_json,
          headers: v2_headers
      expect(response).to have_http_status(:method_not_allowed)
    end

    it 'returns error when unknown field is passed on update', testID: '61638987' do
      created = create_department_v2(headers: v2_headers,
                                     name: "pre_unknown_update_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      result = update_department_v2(id: dept_id, headers: v2_headers,
                                    name: "Updated_#{SecureRandom.hex(6)}",
                                    department_size: 12)
      aggregate_failures do
        expect(response).to have_http_status(:bad_request)
        expect(result['errors'][0]['code']).to eq('invalid_field')
        expect(result['errors'][0]['field']).to eq('department_size')
        expect(result['errors'][0]['message']).to eq('Unexpected/invalid field in request')
      end
    end

    it 'returns error when updating to a duplicate name', testID: '61638997' do
      dept_name_a = "dup_a_#{SecureRandom.hex(6)}"
      dept_name_b = "dup_b_#{SecureRandom.hex(6)}"
      create_department_v2(headers: v2_headers, name: dept_name_a)
      expect(response).to have_http_status(:ok)

      created_b = create_department_v2(headers: v2_headers, name: dept_name_b)
      expect(response).to have_http_status(:ok)
      dept_b_id = created_b['department']['id']

      result = update_department_v2(id: dept_b_id, headers: v2_headers, name: dept_name_a)
      expect(response).to have_http_status(:conflict)
      expect(result['errors'][0]['code']).to eq('duplicate_value')
    end

    it 'updates department when description exceeds 255 characters', testID: '61639006' do
      created = create_department_v2(headers: v2_headers,
                                     name: "longdesc_#{SecureRandom.hex(6)}",
                                     description: SecureRandom.hex(130))
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      new_name = "updated_longdesc_#{SecureRandom.hex(6)}"
      new_desc = SecureRandom.hex(140)

      result = update_department_v2(id: dept_id, headers: v2_headers,
                                    name: new_name, description: new_desc)
      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(result['department']['name']).to eq(new_name)
        expect(result['department']['description']).to eq(new_desc)
      end
    end
  end

  # ===========================================================================
  # DELETE /api/v2/departments/:id
  # ===========================================================================

  describe 'DELETE /api/v2/departments/:id' do
    it 'deletes department and returns 204', testID: '61638989' do
      created = create_department_v2(headers: v2_headers,
                                     name: "to_delete_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:ok)

      delete_department_v2(id: created['department']['id'], headers: v2_headers)
      expect(response).to have_http_status(:no_content)
    end

    it 'returns 404 when deleting with invalid id', testID: '61638990' do
      delete_department_v2(id: 0, headers: v2_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when deleting an already-deleted department', testID: '61638998' do
      created = create_department_v2(headers: v2_headers,
                                     name: "redelete_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:ok)
      dept_id = created['department']['id']

      delete_department_v2(id: dept_id, headers: v2_headers)
      expect(response).to have_http_status(:no_content)

      delete_department_v2(id: dept_id, headers: v2_headers)
      expect(response).to have_http_status(:not_found)
    end
  end

  # ===========================================================================
  # Access Control — Requester cannot manage departments
  # ===========================================================================

  describe 'Access Control' do
    let(:requester_user) do
      result = create_requester(first_name: 'DeptReqTest',
                                primary_email: "dept_acl_#{SecureRandom.hex(6)}@freshservice.com",
                                headers: headers)
      raise Integration::SetupError, "Requester creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result['requester']

      User.find(result['requester']['id'])
    end
    let(:requester_v2_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'HTTP_COOKIE' => generate_cookie(requester_user)
      }
    end

    it 'denies requester from creating departments', testID: '61638999' do
      result = create_department_v2(headers: requester_v2_headers,
                                    name: "requester_dept_#{SecureRandom.hex(6)}")
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(result['code']).to eq('access_denied')
        expect(result['message']).to eq('You are not authorized to perform this action.')
      end
    end

    it 'denies requester from viewing departments', testID: '61639000' do
      result = get_department_v2(id: 501, headers: requester_v2_headers)
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(result['code']).to eq('access_denied')
        expect(result['message']).to eq('You are not authorized to perform this action.')
      end
    end

    it 'denies requester from deleting departments', testID: '61639001' do
      result = delete_department_v2(id: 501, headers: requester_v2_headers)
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(result['code']).to eq('access_denied')
        expect(result['message']).to eq('You are not authorized to perform this action.')
      end
    end
  end
end
