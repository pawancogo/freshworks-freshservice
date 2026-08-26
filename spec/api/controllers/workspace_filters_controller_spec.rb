# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceFiltersController, type: :controller, v2_controller: true do

  before do
    setup
    stub_private_api
    login_admin
  end

  describe 'GET #index' do
    it 'returns workspace filters with editable_filter_ids' do
      get(:index, params: controller_params({})[:params])
      expect(response).to have_http_status(:ok)
      parsed = JSON.parse(response.body)
      expect(parsed['workspace_filters']).to be_an(Array)
      expect(parsed['meta']).to have_key('editable_filter_ids')
    end
  end

  describe 'POST #create' do
    let(:filter_params) do
      {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
    end

    it 'creates a filter successfully' do
      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
    end

    it 'invalid body renders errors on validation' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params({})[:params])
      expect(response).to have_http_status(:bad_request)
    end

    it 'renders errors on failure' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      allow_any_instance_of(CustomWorkspaceFilter).to receive(:save).and_return(false)
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(500)
    end
  end

  describe 'GET #show' do
    it 'renders the workspace filter default all' do
      get(:show, params: construct_params({id:'all'})[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'renders the workspace filter default active' do
      get(:show, params: construct_params({id:'active'})[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'renders the workspace filter default inactive' do
      get(:show, params: construct_params({id:'inactive'})[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'have access for newly created filter' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params = {
          'name': 'Test Filter',
          'visibility': 3,
          'query_hash': [
            {
              'value': [
                '3'
              ],
              'condition': 'state',
              'operator': 'is_in',
              'type': 'default'
            }
          ],
          'order_by': 'created_at',
          'order_type': 'desc'
        }
      # create a filter
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      allow_any_instance_of(CustomWorkspaceFilter).to receive(:has_permission?).and_return(true)
      get(:show, params: construct_params({id:resp['workspace_filter']['id']})[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'denies access if visibility check fails' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params = {
        'name': 'Test Filter New',
        'visibility': 1,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      # create a filter
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      allow_any_instance_of(CustomWorkspaceFilter).to receive(:permission?).and_return(false)
      get(:show, params: construct_params({id:resp['workspace_filter']['id']})[:params])
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'PUT #update' do

    it 'updates successfully' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      # create a filter
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      resp['workspace_filter']['name'] = 'New Name'
      filter_params_updated = {
        'name': 'New Filter Name',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      put(:update, params: construct_params({id:resp['workspace_filter']['id']}, filter_params_updated)[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'returns not found error when invalid id' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params_updated = {
        'name': 'New Filter Name',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      put(:update, params: construct_params({id:-1}, filter_params_updated)[:params])
      expect(response).to have_http_status(404)
    end
    it 'renders errors on failure' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)

      # Create a filter first
      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': ['3'],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)

      # Stub save to fail on update
      allow_any_instance_of(CustomWorkspaceFilter).to receive(:save).and_return(false)
      put(:update, params: construct_params({ id: resp['workspace_filter']['id'] }, filter_params)[:params])
      expect(response).to have_http_status(500)
    end
  end

  describe 'POST #star' do
    it 'adds filter to starred list' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      # create a filter
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      User.current.starred_workspace_filters = []
      workspace_filter_id = resp['workspace_filter']['id']
      post(:star, params: construct_params({id:workspace_filter_id})[:params])
      expect(response).to have_http_status(:ok)
      expect(User.current.starred_workspace_filters).to include(workspace_filter_id)
    end
    it 'does not add id if already starred' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)

      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': ['3'],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      workspace_filter_id = resp['workspace_filter']['id']
      User.current.starred_workspace_filters = [workspace_filter_id]

      expect do
        post(:star, params: construct_params({ id: workspace_filter_id })[:params])
      end.not_to change { User.current.starred_workspace_filters }

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'POST #unstar' do
    it 'removes filter from starred list' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': [
              '3'
            ],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      # create a filter
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      User.current.starred_workspace_filters = []
      workspace_filter_id = resp['workspace_filter']['id']
      post(:star, params: construct_params({id:workspace_filter_id})[:params])
      expect(response).to have_http_status(:ok)
      expect(User.current.starred_workspace_filters).to include(workspace_filter_id)
      post(:unstar, params: construct_params({id:workspace_filter_id})[:params])
      expect(response).to have_http_status(:ok)
      expect(User.current.starred_workspace_filters).not_to include(workspace_filter_id)
    end
    it 'does nothing if id is not starred' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)

      filter_params = {
        'name': 'Test Filter',
        'visibility': 3,
        'query_hash': [
          {
            'value': ['3'],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }
      post(:create, params: construct_params(filter_params)[:params])
      expect(response).to have_http_status(:created)
      resp = JSON.parse(response.body)
      workspace_filter_id = resp['workspace_filter']['id']
      User.current.starred_workspace_filters = []
      # Persist so the reloaded user (from session in the request) has [] in DB
      User.current.save(validate: false)

      expect do
        post(:unstar, params: construct_params({ id: workspace_filter_id })[:params])
      end.not_to change { User.current.starred_workspace_filters }

      expect(response).to have_http_status(:ok)
    end
  end
  describe 'POST #create validations' do
    let(:base_params) do
      {
        'order_by': 'created_at',
        'order_type': 'desc',
        'query_hash': [
          {
            'value': ['3'],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'visibility': 3
      }
    end

    it 'returns validation error for invalid query_hash type' do
      post(:create, params: construct_params(base_params.merge(query_hash: '[invalid_string]'))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'query_hash',
                                      'code' => 'datatype_mismatch',
                                      'message' => 'The value provided is of type String.It should be of type Array'
                                    )
                                  )
    end

    it 'returns validation error for missing name' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.except(:name))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'name',
                                      'code' => 'missing_field',
                                      'message' => 'This field cannot be empty'
                                    )
                                  )
    end

    it 'returns validation error for name longer than maximum allowed length' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      long_name = 'a' * 256
      post(:create, params: construct_params(base_params.merge(name: long_name))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'name',
                                      'code' => 'invalid_value',
                                      'message' => 'Has 256 characters, it can have maximum of 255 characters'
                                    )
                                  )
    end

    it 'returns validation error for missing order_by' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.except(:order_by))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'order_by',
                                      'code' => 'missing_field',
                                      'message' => 'This field cannot be empty'
                                    )
                                  )
    end

    it 'returns validation error for invalid order_type' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.merge(order_type: 'wrong_value'))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'order_type',
                                      'code' => 'invalid_value',
                                      'message' => "It should be one of these values: 'asc,desc,ASC,DESC'"
                                    )
                                  )
    end

    it 'returns validation error for missing visibility' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.except(:visibility))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'visibility',
                                      'code' => 'missing_field',
                                      'message' => 'This field cannot be empty'
                                    )
                                  )
    end

    it 'returns validation error for unsupported visibility' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.merge(visibility: 999))[:params])
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'visibility',
                                      'code' => 'invalid_value',
                                      'message' => "It should be one of these values: '#{Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys.join(',')}'"
                                    )
                                  )
    end

    it 'returns validation error when group_id is present but visibility is not group_agents' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      post(:create, params: construct_params(base_params.merge(group_id: 2))[:params]) # group_id present but visibility is 3
      parsed = JSON.parse(response.body)
      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'group_id',
                                      'code' => 'invalid_value',
                                      'message' => 'must be blank'
                                    )
                                  )
    end

    it 'returns validation error when group_id is invalid' do
      account = Account.first
      allow(Account).to receive(:current).and_return(account)
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)

      invalid_group_id_params = {
        'name': 'Invalid Group Filter',
        'visibility': 1, # assuming 1 == group_agents
        'group_id': 9999, # doesn't exist in stubbed cache
        'query_hash': [
          {
            'value': ['3'],
            'condition': 'state',
            'operator': 'is_in',
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }

      post(:create, params: construct_params(invalid_group_id_params)[:params])
      parsed = JSON.parse(response.body)

      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'group_id',
                                      'code' => 'invalid_value',
                                      'message' => 'must be blank'
                                    )
                                  )
    end

    it 'returns validation error when query_hash has missing condition and operator' do
      fake_custom_fields = [
        { name: 'cf_age' },
        { name: 'cf_location' },
        { name: 'cf_name' }
      ]

      mock_client = instance_double('Client')
      allow(Client).to receive(:first).and_return(mock_client)

      # Allow any instance of Client to return the fake fields
      allow(mock_client).to receive(:custom_field_hash_v2).and_return(fake_custom_fields)
      invalid_query_hash_params = {
        'name': 'Filter With Invalid Query Hash',
        'visibility': 3,
        'query_hash': [
          {
            'value': ['3'],
            # missing 'condition' and 'operator'
            'type': 'default'
          }
        ],
        'order_by': 'created_at',
        'order_type': 'desc'
      }

      post(:create, params: construct_params(invalid_query_hash_params)[:params])
      parsed = JSON.parse(response.body)

      expect(response).to have_http_status(:bad_request)
      expect(parsed['errors']).to include(
                                    a_hash_including(
                                      'field' => 'query_hash[0]',
                                      'message' => a_string_including('condition: This field cannot be empty', 'operator: This field cannot be empty')
                                    )
                                  )
    end
  end

  describe '#load_object' do
    it 'renders 404 if @item is nil' do
      allow(controller).to receive(:scoper).and_return(double(find_by: nil))
      put :update, params: { id: 999, workspace_filter: { name: 'Test' } }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe '#sanitize_params' do
    it 'sets visibility for non-privileged user' do
      user = @account.users.first
      params = ActionController::Parameters.new(workspace_filter: { visibility: 1, group_id: 2 })
      allow(controller).to receive(:params).and_return(params)
      allow(controller).to receive(:privilege?).with(:view_workspace).and_return(false)
      allow(controller).to receive(:current_user).and_return(user)
      controller.send(:sanitize_params)
      expect(params[:workspace_filter][:visibility]).to be_a(ActionController::Parameters)
    end

    it 'sets query_hash to nil if advanced_query_hash is present' do
      params = ActionController::Parameters.new(workspace_filter: { advanced_query_hash: 'something', query_hash: 'something' })
      allow(controller).to receive(:params).and_return(params)
      controller.send(:sanitize_params)
      expect(params[:workspace_filter][:query_hash]).to be_nil
    end
  end

  describe '#check_user_permission' do
    it 'calls access_denied if user is not permitted' do
      item = double('CustomWorkspaceFilter', is_a?: true, accessible: double(user_id: 2))
      allow(controller).to receive(:instance_variable_get).with(:@item).and_return(item)
      allow(controller).to receive(:current_user).and_return(double(id: 1))
      allow(controller).to receive(:privilege?).with(:manage_workspace).and_return(false)
      expect(controller).to receive(:access_denied)
      controller.send(:check_user_permission)
    end
  end

  describe '#set_model_query_hash' do
    it 'does not call to_system_format if data_hash is "[]"' do
      params = ActionController::Parameters.new(workspace_filter: { data_hash: '[]' })
      allow(controller).to receive(:params).and_return(params)
      expect_any_instance_of(Workspaces::WorkspaceQueryHelper).not_to receive(:to_system_format)
      controller.send(:set_model_query_hash)
    end
  end

  describe '#transform_single_response' do
    it 'sets visibility for single_workspace_mode' do
      item = { query_hash: [{}], visibility: 2 }
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 1)
      stub_const('Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN', { all_agents: 1, workspace_agents: 2 })
      stub_const('Workspace', double(single_workspace_mode: true))
      allow(controller).to receive(:transform_queries).and_return(item)
      result = controller.send(:transform_single_response, item)
      expect(result[:visibility]).to eq(1)
    end
  end

  describe '#transform_queries' do
    it 'sets meta if present in result_hash' do
      item = { query_hash: [{}] }
      result_hash = { query_hash: [{}], meta: { foo: 'bar' } }
      helper = double(to_json: result_hash)
      allow(Workspaces::WorkspaceQueryHelper).to receive(:new).and_return(helper)
      controller.send(:transform_queries, item, :query_hash)
      expect(item[:meta]).to eq({ foo: 'bar' })
    end
  end
  describe '#get_custom_workspace_views' do
    let(:controller) { WorkspaceFiltersController.new }
    let(:user) { double('User') }
    let(:filter1) do
      double('CustomWorkspaceFilter', id: 1, name: 'Test Name', accessible: double(user_id: 10))
    end
    let(:filter2) do
      double('CustomWorkspaceFilter', id: 2, name: 'Another Name', accessible: double(user_id: 20))
    end
    let(:scoper) { double('Scoper') }

    before do
      allow(controller).to receive(:current_user).and_return(user)
      allow(controller).to receive(:scoper).and_return(scoper)
      allow(scoper).to receive(:my_workspace_filters).with(user).and_return([filter1, filter2])
    end

    it 'returns an array of custom view hashes with unescaped names' do
      result = controller.send(:get_custom_workspace_views)
      expect(result).to eq([
                             { id: 1, name: 'Test Name', user_id: 10, default: false },
                             { id: 2, name: 'Another Name', user_id: 20, default: false }
                           ])
    end
  end

  describe '#build_object' do
    let(:controller) { WorkspaceFiltersController.new }
    let(:params) { ActionController::Parameters.new(workspace_filter: { visibility: 1 }) }
    let(:item) { double('CustomWorkspaceFilter', workspace_id: nil, visibility: nil) }

    before do
      allow(controller).to receive(:params).and_return(params)
      allow(controller).to receive(:cname).and_return(:workspace_filter)
      allow(controller).to receive(:set_model_query_hash)
      allow(CustomWorkspaceFilter).to receive(:deserialize_from_params).and_return(item)
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 1)
      allow(item).to receive(:workspace_id=)
      allow(item).to receive(:visibility=)
    end

    it 'calls render_custom_errors when validate! returns truthy' do
      allow(item).to receive(:validate!).and_return(true)
      expect(controller).to receive(:render_custom_errors).with(item)
      controller.send(:build_object)
    end

    it 'does not call render_custom_errors when validate! returns falsey' do
      allow(item).to receive(:validate!).and_return(false)
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:build_object)
    end
  end

  describe '#process_update_filter' do
    let(:controller) { WorkspaceFiltersController.new }
    let(:params) { ActionController::Parameters.new(workspace_filter: { visibility: 1 }) }
    let(:item) { double('CustomWorkspaceFilter', visibility: nil) }

    before do
      allow(controller).to receive(:params).and_return(params)
      allow(controller).to receive(:cname).and_return(:workspace_filter)
      allow(controller).to receive(:set_model_query_hash)
      allow(controller).to receive(:render_custom_errors)
      allow(item).to receive(:deserialize_from_params)
      allow(item).to receive(:visibility=)
      controller.instance_variable_set(:@item, item) # Ensure @item is set
    end

    it 'calls render_custom_errors when validate! returns truthy' do
      allow(item).to receive(:validate!).and_return(true)
      expect(controller).to receive(:render_custom_errors).with(item)
      controller.send(:process_update_filter)
    end

    it 'does not call render_custom_errors when validate! returns falsey' do
      allow(item).to receive(:validate!).and_return(false)
      expect(controller).not_to receive(:render_custom_errors)
      controller.send(:process_update_filter)
    end
  end

  describe '#transform_single_response' do
    let(:controller) { WorkspaceFiltersController.new }

    it 'returns the item unchanged if :query_hash is missing' do
      item = { foo: 'bar', visibility: 2 }
      result = controller.send(:transform_single_response, item)
      expect(result).to eq(item)
    end
  end

  private

  def wrap_cname(params = {})
    params
  end
end
