# components/instance_management/spec/controllers/instance_management/internal_instance_config_controller_spec.rb
# frozen_string_literal: true
require('spec_helper')

RSpec.describe InstanceManagement::InternalInstanceConfigController, type: :controller do
  routes { InstanceManagement::Engine.routes }
  let(:account) { Account.current }

  let(:valid_headers) do
    {
      'X-sandbox-service' => 'test_service'
    }
  end

  let(:invalid_headers) do
    {
      'X-sandbox-service' => 'test_service',
      'X-sandbox-secret' => 'invalid_secret'
    }
  end

  # let(:valid_params) do
  #
  # end
  def valid_params
    @valid_params ||= {
      account_id: 1,
      user_id: 1,
      model_id: 1,
      model_namespace: 'Itil::Department',
      model_config: 'DepartmentConfiguration',
      request_action_type: 'create',
      entity_api_name: 'hr_department',
      workspace_id: nil,
      title: 'Hr department',
      visible: true,
      required: true,
      parent_entity_api_name: nil,
      parent_module_type: nil,
      parent_ws_id: 1
    }
  end

  let(:invalid_params) do
    valid_params.except(:model_id)
  end

  before(:each) do
    @service_rec = InstanceService.find_or_initialize_by(name: 'test_service', host_url: 'test_service.freshservice.com/instance-management/sdk')
    @service_rec.save!
    module_mapping_args = {
      instance_service_id: @service_rec.id,
      module_name: 'Itil::Department',
      module_config_name: 'DepartmentConfiguration',
      module_config_data: { global: true, has_dependency: true },
      status: 3
    }
    @instance_service_module_mapping = InstanceServiceModuleMapping.find_by(module_config_name: 'DepartmentConfiguration') || InstanceServiceModuleMapping.create!(module_mapping_args)
  end

  before(:each) do
    Account.first.make_current
    User.first.make_current
    allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
    Account.current.enable_er_sandbox_sdk!
    allow(InstanceService).to receive(:find_by).with({name: 'test_service'}).and_return(@service_rec)
  end

  after(:all) do
    @service_rec&.destroy
    @instance_service_module_mapping&.destroy
    Account.first.make_current
    Account.current.clear_er_sandbox_sdk!
  end

  def set_valid_creds
    return if @valid_creds

    valid_params[:account_id] = Account.current.id
    valid_params[:user_id] = account.users.first.id
    valid_headers['X-sandbox-secret'] = @service_rec.decrypted_primary_token
    @valid_creds = true
  end

  describe 'POST #instance_config' do

    context 'with valid headers and params' do
      it 'returns a successful response' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with invalid headers' do
      let(:invalid_headers) do
        {
          'X-sandbox-service' => 'test_service',
          'X-sandbox-secret' => 'invalid_secret'
        }
      end

      it 'returns an unauthorized response when service name is not passed' do
        request.headers.merge!(invalid_headers.except('X-sandbox-service'))
        expect(Rails.logger).to receive(:error).with('Service name not present in header').exactly(1).times
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)['error']).to eq('Service name not present in header')
      end

      it 'returns an unauthorized response when service is not present' do
        request.headers.merge!(invalid_headers)
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'with invalid params' do
      it 'returns an bad response when account id is not valid' do
        request.headers.merge!(valid_headers)
        allow(Account).to receive(:find_by).with(id: '1').and_return(nil)
        expect(Rails.logger).to receive(:error).with('Invalid account id: 1 is passed in the request').exactly(1).times
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Invalid account id: 1 is passed in the request')
      end

      it 'returns an bad response when user id is not valid' do
        request.headers.merge!(valid_headers)
        allow(User).to receive(:find_by).with(id: '100').and_return(nil)
        expect(Rails.logger).to receive(:error).with('Invalid user id: 100 is passed in the request').exactly(1).times
        post :instance_config, params: valid_params.merge({ user_id: 100 })
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Invalid user id: 100 is passed in the request')
      end

      it 'returns an bad response when account is not present in account table' do
        request.headers.merge!(valid_headers)
        expect(Rails.logger).to receive(:error).with(/check_shard_status/).exactly(1).times
        expect(Rails.logger).to receive(:error).with('ActiveRecord::RecordNotFound').exactly(1).times
        post :instance_config, params: valid_params.merge({ account_id: 100 })
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('ActiveRecord::RecordNotFound')
      end
    end

    context 'raise error' do
      it 'returns a bad request for creation/updation failure' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        inst = InstanceManagement::InstanceConfiguration.new(id: 1,
                                                             account_id: Account.current.id,
                                                             entity_type: valid_params[:model_namespace],
                                                             entity_id: valid_params[:model_id],
                                                             module_type: valid_params[:model_config],
                                                             workspace_api_name: 'global')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:instance_configurations).and_return([inst])
        allow(account.instance_configurations).to receive(:find_or_initialize_by).and_return(inst)
        allow(inst).to(receive(:save!)).and_raise('Error while saving record')
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Error while create instance configuration')

        post :instance_config, params: valid_params.merge(request_action_type: 'update')
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Error while update instance configuration')
      end

      it 'returns a bad request for deletion failure' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        inst = InstanceManagement::InstanceConfiguration.new(id: 1,
                                                             account_id: Account.current.id,
                                                             entity_type: valid_params[:model_namespace],
                                                             entity_id: valid_params[:model_id],
                                                             module_type: valid_params[:model_config],
                                                             workspace_api_name: 'global')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:instance_configurations).and_return([inst])
        allow(account.instance_configurations).to receive(:find_by).and_return(nil)
        expect_any_instance_of(InstanceManagement::InstanceConfiguration).not_to(receive(:destroy))
        post :instance_config, params: valid_params.merge(request_action_type: 'destroy')
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(JSON.parse(response.body)['instance_configuration'])).to be_empty
        expect(JSON.parse(response.body)['status']).to eq(true)
      end

      it 'returns a bad request for skipping instance config population' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:can_populate_instance_configuration?).and_return(false)
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Skipping to populate instance configuration as account is neither sandbox enabled nor sandbox!')
      end
    end

    context 'with missing mandatory params' do
      it 'returns a bad request response' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        post :instance_config, params: invalid_params
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'with destroy action' do
      it 'returns a successful response' do
        set_valid_creds
        request.headers.merge!(valid_headers)
        inst = InstanceManagement::InstanceConfiguration.new(id: 1,
                                                             account_id: Account.current.id,
                                                             entity_type: valid_params[:model_namespace],
                                                             entity_id: valid_params[:model_id],
                                                             module_type: valid_params[:model_config],
                                                             workspace_api_name: 'global')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:instance_configurations).and_return([inst])
        allow(account.instance_configurations).to receive(:find_by).and_return(inst)

        allow(inst).to receive(:destroy).and_return(true)
        expect(inst).to receive(:destroy)
        post :instance_config, params: valid_params.merge(request_action_type: 'destroy')
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'POST #instance_config_dependency' do
    let(:dependency_params) do
      {
        account_id: '1',
        user_id: '1',
        request_action_type: 'create',
        model_data: {
          workspace_id: '1'
        },
        primary_data: {
          model_id: '1',
          model_namespace: 'Itil::Department',
          model_config: 'DepartmentConfiguration',
          workspace_id: '1',
          head_id: '1'
        },
        sandbox_data: {
          api_markers: [
            {
              workspace_id: '1',
              model_namespace: 'User',
              source_value: '1',
              model_config: 'UserConfiguration',
              marker_id: '1'
            }
          ]
        },
        api_name: 'hr_department',
        workspace_id: '1',
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration'
      }
    end

    def create_marker_val
      dependency_params[:account_id] = Account.current.id.to_s
      dependency_params[:user_id] = account.users.first.id.to_s
      marker = dependency_params[:sandbox_data][:api_markers].first
      [[{ workspace_id: marker[:workspace_id], entity_type: marker[:model_namespace], entity_id: marker[:source_value], module_type: marker[:model_config], marker_id: marker[:marker_id] }], marker]
    end

    def create_instance_configuration
      primary_data = dependency_params[:primary_data]
      InstanceManagement::InstanceConfiguration.new(
        id: 1,
        account_id: Account.current.id,
        entity_type: primary_data[:entity_type],
        entity_id: primary_data[:entity_id],
        module_type: primary_data[:module_type],
        workspace_api_name: 'global'
      )
    end

    def setup_account_mocks(inst)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:instance_configurations).and_return([inst])
      allow(account.instance_configurations).to receive(:find_by).and_return(inst)
    end

    def success_instance_config_dep_mocks
      request.headers.merge!(valid_headers)
      marker_val, marker = create_marker_val
      inst = create_instance_configuration
      setup_account_mocks(inst)
      worker_mock_success_scenario(marker_val, marker, inst)
    end

    def worker_mock_success_scenario(marker_val, marker, inst)
      additional_meta = {
        account_id: Account.current.id.to_s,
        user_id: account.users.first.id.to_s,
        # workspace_id: '1',
        entity_type: 'Itil::Department',
        module_type: 'DepartmentConfiguration',
        flow_type: nil,
        config_set_id: nil,
        service_id: @service_rec.id
      }
      worker_args = { account_id: Account.current.id.to_s, records: [dependency_params.to_h.deep_stringify_keys], additional_meta: additional_meta }
      puts worker_args.inspect
      allow(SidekiqWorker).to receive(:enqueue).with(InstanceManagement::StoreDependenciesWorker, worker_args).and_return(true)
    end

    context 'with valid headers and params' do
      it 'returns a successful response' do
        valid_headers['X-sandbox-secret'] = @service_rec.decrypted_primary_token
        request.headers.merge!(valid_headers)
        post :instance_config_dependency, params: dependency_params
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['message']).to eq('Job enqueued to store dependencies')
      end
    end

    context 'with invalid headers' do
      it 'returns an unauthorized response' do
        request.headers.merge!(invalid_headers)
        post :instance_config_dependency, params: dependency_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'with missing mandatory params' do
      it 'returns a bad request response' do
        request.headers.merge!(valid_headers)
        post :instance_config_dependency, params: dependency_params.except(:account_id)
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe 'POST #bulk_instance_config' do
    def valid_params_bulk
      @valid_params_bulk ||= {
        records: [
          valid_params
        ],
        request_action_type: 'create',
        flow_type: 'clone',
        config_set_id: 1,
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration',
        account_id: Account.current.id
      }
    end

    let(:invalid_params) { { records: [] } }

    before(:each) do
      valid_params_bulk[:user_id] = User.first.make_current.id
    end

    before(:each) do
      set_valid_creds
      request.headers.merge!(valid_headers)
    end

    context 'when all records are valid' do
      it 'returns a success response when user id is 0' do
        valid_params_bulk[:user_id] = 0
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        expect(controller).to receive(:handle_config_set_items).exactly(1).times
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id.to_s, '1', @service_rec.id, 'configuration_meta').exactly(1).times
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
      it 'returns a success response when user id is -1' do
        valid_params_bulk[:user_id] = -1
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        expect(controller).to receive(:handle_config_set_items).exactly(1).times
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id.to_s, '1', @service_rec.id, 'configuration_meta').exactly(1).times
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
      it 'returns a success response' do
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        expect(controller).to receive(:handle_config_set_items).exactly(1).times
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id.to_s, '1', @service_rec.id, 'configuration_meta').exactly(1).times
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when no records are valid' do
      it 'returns an early failure response' do
        invalid_params_bulk = valid_params_bulk.deep_dup
        invalid_params_bulk[:records] = invalid_params_bulk[:records].map { |record| record.except(:model_id) }
        post :bulk_instance_config, params: invalid_params_bulk
        expect(response).to have_http_status(:unprocessable_entity)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['status']).to eq('failed')
        expect(parsed_response['total_records']).to eq(1)
        expect(parsed_response['successful_records']).to eq(0)
        expect(parsed_response['failed_records']).to eq(1)
        expect(parsed_response['errors'].first['error']).to eq('Missing required parameters: model_id')
      end

      it 'returns an validation error on passing no records' do
        invalid_params_bulk = valid_params_bulk.deep_dup
        invalid_params_bulk[:records] = []
        post :bulk_instance_config, params: invalid_params_bulk
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Bulk request should contain an array of records')
      end
    end

    context 'when bulk upsert fails' do
      it 'returns an early failure response with error message' do
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_raise(StandardError.new('sql error'))
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors'].first['error']).to eq('Bulk import failed: sql error')
      end
    end

    context 'when clone flow is true' do
      it 'handles config set items and updates redis' do
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        allow(controller).to receive(:handle_config_set_items).and_return(true)
        allow(controller).to receive(:update_redis_if_needed).and_return(true)
        expect(controller).to receive(:handle_config_set_items).exactly(1).times
        expect(controller).to receive(:update_redis_if_needed).exactly(1).times
        expect(controller).to receive(:bulk_upsert_instance_config).exactly(1).times
        expect(controller).to receive(:pre_validate_records).exactly(1).times
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when clone flow is false' do
      it 'does not handle config set items' do
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        allow(controller).to receive(:update_redis_if_needed).and_return(true)
        expect(controller).to receive(:handle_config_set_items)
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when copy_only_referred is present in module_config_data' do
      it 'does not call handle_config_set_items' do
        # Update the module mapping to include copy_only_referred
        @instance_service_module_mapping.module_config_data = { global: true, has_dependency: true, copy_only_referred: true }
        @instance_service_module_mapping.save!

        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        allow(controller).to receive(:update_redis_if_needed).and_return(true)

        # Expect handle_config_set_items NOT to be called
        expect(controller).not_to receive(:handle_config_set_items)

        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)

        # Reset for other tests
        @instance_service_module_mapping.module_config_data = { global: true, has_dependency: true }
        @instance_service_module_mapping.save!
      end
    end

    context 'when copy_only_referred is blank in module_config_data' do
      it 'calls handle_config_set_items' do
        # Ensure module_config_data does not have copy_only_referred (or it's nil/blank)
        @instance_service_module_mapping.module_config_data = { global: true, has_dependency: true }
        @instance_service_module_mapping.save!

        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        allow(controller).to receive(:update_redis_if_needed).and_return(true)

        # Expect handle_config_set_items to be called since copy_only_referred is blank
        expect(controller).to receive(:handle_config_set_items).with(valid_params_bulk[:records], kind_of(ActionController::Parameters))

        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:ok)
      end
    end

    context '#update_redis_if_needed' do
      it 'calls update_redis_if_needed with valid params' do
        Thread.current[:instance_service_id] = @service_rec.id
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id, 1, @service_rec.id, 'configuration_meta').and_return(true).exactly(1).times
        result = controller.safe_send(:update_redis_if_needed, valid_params_bulk, 'configuration_meta')
        expect(result).to eq(true)
      end

      it 'calls update_redis_if_needed for live sync' do
        Thread.current[:instance_service_id] = @service_rec.id
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id, 1, @service_rec.id, 'configuration_meta').exactly(0).times
        result = controller.safe_send(:update_redis_if_needed, valid_params_bulk.merge({ flow_type: 'live' }), 'configuration_meta')
        expect(result).to eq(nil)
      end

      it 'calls update_redis_if_needed and return nil if config set id is not present' do
        Thread.current[:instance_service_id] = @service_rec.id
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id, 1, @service_rec.id, 'configuration_meta').exactly(0).times
        result = controller.safe_send(:update_redis_if_needed, valid_params_bulk.except(:config_set_id), 'configuration_meta')
        expect(result).to eq(nil)
      end

      it 'calls update_redis_if_needed and return nil if instance service id is nil' do
        Thread.current[:instance_service_id] = nil
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id, 1, @service_rec.id, 'configuration_meta').exactly(0).times
        result = controller.safe_send(:update_redis_if_needed, valid_params_bulk, 'configuration_meta')
        expect(result).to eq(nil)
      end
    end
  end

  describe '#bulk_instance_config_dependency' do
    def model_data1
      {
        model_id: '1',
        model_data: {
          workspace_id: '10'
        },
        sandbox_data: { api_markers: [
          {
            workspace_id: '10',
            model_namespace: 'User',
            source_value: '1',
            model_config: 'UserConfiguration',
            marker_id: '123'
          }
        ] },
        primary_data: {
          model_namespace: 'Itil::Department',
          model_id: '1',
          model_config: 'DepartmentConfiguration',
        }
      }
    end

    def model_data2
      {
        model_id: '2',
        model_data: {
          workspace_id: '10'
        },
        sandbox_data: { api_markers: [{
                                        workspace_id: '10',
                                        model_namespace: 'User',
                                        source_value: '1',
                                        model_config: 'UserConfiguration',
                                        marker_id: '123'
                                      }] },
        primary_data: {
          model_namespace: 'Itil::Department',
          model_id: '2',
          model_config: 'DepartmentConfiguration',
        }
      }
    end

    def valid_dep_params_bulk
      @valid_dep_params_bulk ||= {
        records: [model_data1, model_data2],
        request_action_type: 'create',
        flow_type: 'clone',
        config_set_id: 1,
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration',
        account_id: Account.current.id,
        user_id: User.first.make_current.id,
        workspace_id: Workspace.first.id
      }.deep_stringify_keys!
    end

    let(:invalid_params) { { records: [] } }

    before(:each) do
      valid_dep_params_bulk[:user_id] = @agent.id
      set_valid_creds
      request.headers.merge!(valid_headers)
    end

    context 'when there are no records' do
      it 'returns an error message' do
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk.merge({ records: [] })
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Bulk request should contain an array of records')
      end
    end

    context 'when there are valid records' do
      def setup_bulk_config_dep_mocks
        allow(controller).to receive(:validate_ic_dependency_params).and_return(true)
      end

      def setup_bulk_config_dep_dependencies
        allow(controller).to receive(:update_redis_if_needed).and_return(true)
        allow(controller).to receive(:find_instance_config).and_return(true)
        allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
      end

      def bulk_config_dep_mock
        setup_bulk_config_dep_mocks
        setup_bulk_config_dep_dependencies
      end

      it 'processes records successfully' do
        bulk_config_dep_mock
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['status']).to eq('success')
        expect(JSON.parse(response.body)['processing_records']['record_indexes']).to eq([0, 1])
        expect(JSON.parse(response.body)['processing_records']['message']).to eq('Job enqueued to store dependencies')
      end

      it 'processes remaining records successfully though api marker is not present' do
        bulk_config_dep_mock
        dep_params_bulk = valid_dep_params_bulk.deep_dup
        dep_params_bulk['records'].last.except!(:sandbox_data)
        post :bulk_instance_config_dependency, params: dep_params_bulk

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['status']).to eq('success')
        expect(JSON.parse(response.body)['processing_records']['record_indexes']).to eq([0, 1])
        expect(JSON.parse(response.body)['processing_records']['message']).to eq('Job enqueued to store dependencies')
      end

      it 'processes remaining records successfully for only api marker type is 1' do
        bulk_config_dep_mock
        dep_params_bulk = valid_dep_params_bulk.deep_dup
        dep_params_bulk['records'].last['sandbox_data']['api_markers'].first['marker_type'] = 2
        post :bulk_instance_config_dependency, params: dep_params_bulk
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['status']).to eq('success')
        expect(JSON.parse(response.body)['processing_records']['record_indexes']).to eq([0, 1])
        expect(JSON.parse(response.body)['processing_records']['message']).to eq('Job enqueued to store dependencies')
      end
    end

    context 'when some records fail validation or processing' do
      it 'returns failed status with error details for failed records' do
        allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
        allow(controller).to receive(:validate_permission).and_return(true)
        allow(controller).to receive(:validate_bulk_request).and_return(true)
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk.merge({ flow_type: 'invalid' })

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Invalid flow_type. Allowed values are: live, clone')
      end

      it 'skips populating to instance configuration' do
        allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(false)
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Skipping to populate instance configuration as account is neither sandbox enabled nor sandbox!')
      end
    end

    context 'when an unexpected exception is raised during processing' do
      it 'catches the exception and logs it' do
        allow(controller).to receive(:validate_ic_dependency_params).and_raise(StandardError, 'Instance configuration not present for the given parameters')
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['status']).to eq('failed')
        expect(JSON.parse(response.body)['errors'].first).to eq({ 'error' => 'Instance configuration not present for the given parameters', 'record_index' => 0 })
      end
    end

    context 'when redis needs to be updated' do
      it 'calls update_redis_if_needed' do
        allow(controller).to receive(:process_record).and_return(true)
        expect(controller).to receive(:update_redis_last_activity_time).with(Account.current.id.to_s, '1', @service_rec.id, 'configuration_data').exactly(1).times
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
      end
    end

    context 'when the job successfully processes all records' do
      it 'returns a success response with all records processed' do
        allow(controller).to receive(:find_instance_config).and_return(true)
        allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk

        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)['status']).to eq('success')
        expect(JSON.parse(response.body)['processing_records']['record_indexes']).to eq([0, 1])
      end
    end

    context 'when some records are invalid and others are valid' do
      it 'returns errors for failed records and successful indices for successful records' do
        allow(controller).to receive(:validate_ic_dependency_params).with(valid_dep_params_bulk['records'][0], true).and_return(true)
        allow(controller).to receive(:validate_ic_dependency_params).with(valid_dep_params_bulk['records'][1], true).and_raise(StandardError, 'validation failed: primary_data cannot be nil')
        allow(controller).to receive(:find_instance_config).with(valid_dep_params_bulk['records'][0][:primary_data]).and_return(InstanceManagement::InstanceConfiguration.new(id: 1, account_id: 1))

        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['status']).to eq('failed')
        expect(JSON.parse(response.body)['errors'].size).to eq(1)
        expect(JSON.parse(response.body)['errors'][0]['record_index']).to eq(1)
        expect(JSON.parse(response.body)['errors'][0]['error']).to eq('validation failed: primary_data cannot be nil')
        expect(JSON.parse(response.body)['processing_records']['record_indexes']).to eq([0])
      end
    end
  end

  describe 'POST #export_complete' do
    def valid_export_complete_params
      @valid_export_complete_params ||= {
        account_id: Account.current.id,
        config_set_id: 1,
        error: 'some error message',
        cloned_instance_id: 1,
        total_config_published: 10,
        clone_type: 'configuration_meta'
      }
    end

    before(:each) do
      valid_export_complete_params[:user_id] = User.first.make_current.id
      set_valid_creds
      request.headers.merge!(valid_headers)
      allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
      @config_set = InstanceManagement::ConfigSet.new(id: 1)
      allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: '1').and_return(@config_set)
    end

    context 'validations' do
      it 'returns a failure response' do
        allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(false)
        post :export_complete, params: valid_export_complete_params
        expect(response).to have_http_status(:ok)
      end

      it 'returns error when config set is not found' do
        allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: '1').and_return(nil)

        post :export_complete, params: valid_export_complete_params
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('Config set not present')
      end
    end

    context 'when the export is successful' do
      it 'calls necessary services and returns a successful response' do
        # allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: 1).and_return(InstanceManagement::ConfigSet.new)
        expect(MicroserviceFlowService).to receive(:update_microservice_status).once
        expect(controller).to receive(:fetch_export_complete_status).once
        expect(controller).to receive(:update_redis_total_data_count).exactly(0).times
        post :export_complete, params: valid_export_complete_params.merge({ error: nil })

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['message']).to eq('Export complete hook received')
      end

      it 'calls necessary services and returns a successful response' do
        # allow(InstanceManagement::ConfigSet).to receive(:find_by).with(id: 1).and_return(InstanceManagement::ConfigSet.new)
        expect(MicroserviceFlowService).to receive(:update_microservice_status).once
        expect(controller).to receive(:fetch_export_complete_status).once
        expect(controller).to receive(:update_redis_total_data_count).once
        post :export_complete, params: valid_export_complete_params.merge({ clone_type: 'configuration_data', error: nil })

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['message']).to eq('Export complete hook received')
      end
    end

    context 'when there is an error message' do
      it 'returns a successful response despite the error' do
        args = {
          config_set: @config_set,
          service_id: @service_rec.id,
          new_status: 6,
          error_message: 'some error message'
        }
        allow(MicroserviceFlowService).to receive(:update_microservice_status).with(args)
        allow(MicroserviceFlowService).to receive(:check_and_trigger_import).with({ config_set_id: 1, cloned_instance_id: 1 }).and_return(true)
        post :export_complete, params: valid_export_complete_params
        expect(MicroserviceFlowService).to have_received(:update_microservice_status).with(args)

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['message']).to eq('Export complete hook received')
      end
    end

    context 'when microservice status update fails' do
      before do
        @exc = StandardError.new('Microservice update failed')
        allow(MicroserviceFlowService).to receive(:update_microservice_status).and_raise(@exc)
      end

      it 'logs the error and responds with an error message without backtrace if there is no backtrace' do
        expect(Rails.logger).to receive(:error).with('[InternalInstanceConfigController] Failed to process export_complete :: ')
        expect(Rails.logger).to receive(:error).with(/Microservice update failed/)
        allow(@exc).to receive(:backtrace).and_return(nil)

        post :export_complete, params: valid_export_complete_params.merge({ clone_type: 'configuration_data' })

        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Failed to process callback: Microservice update failed')
      end

      it 'logs the error and responds with an error message' do
        expect(Rails.logger).to receive(:error).with(/Failed to process export_complete/)
        expect(Rails.logger).to receive(:error).with(/Microservice update failed/)

        post :export_complete, params: valid_export_complete_params.merge({ clone_type: 'configuration_data' })

        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Failed to process callback: Microservice update failed')
      end
    end
  end

  describe 'InstanceService failure cases' do
    before(:each) do
      set_valid_creds
      request.headers.merge!(valid_headers)
    end

    def valid_params_bulk
      @valid_params_bulk ||= {
        records: [
          valid_params
        ],
        request_action_type: 'create',
        flow_type: 'clone',
        config_set_id: 1,
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration',
        account_id: Account.current.id
      }
    end

    def model_data1
      {
        model_id: '1',
        model_data: {
          workspace_id: '10'
        },
        sandbox_data: { api_markers: [
          {
            workspace_id: '10',
            model_namespace: 'User',
            source_value: '1',
            model_config: 'UserConfiguration',
            marker_id: '123'
          }
        ] },
        primary_data: {
          model_namespace: 'Itil::Department',
          model_id: '1',
          model_config: 'DepartmentConfiguration',
        }
      }
    end

    def model_data2
      {
        model_id: '2',
        model_data: {
          workspace_id: '10'
        },
        sandbox_data: { api_markers: [{
                                        workspace_id: '10',
                                        model_namespace: 'User',
                                        source_value: '1',
                                        model_config: 'UserConfiguration',
                                        marker_id: '123'
                                      }] },
        primary_data: {
          model_namespace: 'Itil::Department',
          model_id: '2',
          model_config: 'DepartmentConfiguration',
        }
      }
    end

    def valid_dep_params_bulk
      @valid_dep_params_bulk ||= {
        records: [model_data1, model_data2],
        request_action_type: 'create',
        flow_type: 'clone',
        config_set_id: 1,
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration',
        account_id: Account.current.id,
        user_id: User.first.make_current.id,
        workspace_id: Workspace.first.id
      }.deep_stringify_keys!
    end

    def setup_bulk_config_dep_mocks
      allow(controller).to receive(:validate_ic_dependency_params).and_return(true)
    end

    def setup_bulk_config_dep_dependencies
      allow(controller).to receive(:update_redis_if_needed).and_return(true)
      allow(controller).to receive(:find_instance_config).and_return(true)
      allow_any_instance_of(Account).to receive(:can_populate_instance_configuration?).and_return(true)
    end

    def bulk_config_dep_mock
      setup_bulk_config_dep_mocks
      setup_bulk_config_dep_dependencies
    end

    let(:dependency_params) do
      {
        account_id: '1',
        user_id: '1',
        request_action_type: 'create',
        model_data: {
          workspace_id: '1'
        },
        primary_data: {
          model_id: '1',
          model_namespace: 'Itil::Department',
          model_config: 'DepartmentConfiguration',
          workspace_id: '1',
          head_id: '1'
        },
        sandbox_data: {
          api_markers: [
            {
              workspace_id: '1',
              model_namespace: 'User',
              source_value: '1',
              model_config: 'UserConfiguration',
              marker_id: '1'
            }
          ]
        },
        api_name: 'hr_department',
        workspace_id: '1',
        model_namespace: 'Itil::Department',
        model_config: 'DepartmentConfiguration'
      }
    end

    def create_marker_val
      dependency_params[:account_id] = Account.current.id.to_s
      dependency_params[:user_id] = account.users.first.id.to_s
      marker = dependency_params[:sandbox_data][:api_markers].first
      [[{ workspace_id: marker[:workspace_id], entity_type: marker[:model_namespace], entity_id: marker[:source_value], module_type: marker[:model_config], marker_id: marker[:marker_id] }], marker]
    end

    def create_instance_configuration
      primary_data = dependency_params[:primary_data]
      InstanceManagement::InstanceConfiguration.new(
        id: 1,
        account_id: Account.current.id,
        entity_type: primary_data[:entity_type],
        entity_id: primary_data[:entity_id],
        module_type: primary_data[:module_type],
        workspace_api_name: 'global'
      )
    end

    def setup_account_mocks(inst)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:instance_configurations).and_return([inst])
      allow(account.instance_configurations).to receive(:find_by).and_return(inst)
    end

    def success_instance_config_dep_mocks
      request.headers.merge!(valid_headers)
      marker_val, marker = create_marker_val
      inst = create_instance_configuration
      setup_account_mocks(inst)
      worker_mock_success_scenario(marker_val, marker, inst)
    end

    def worker_mock_success_scenario(marker_val, marker, inst)
      additional_meta = {
        account_id: Account.current.id.to_s,
        user_id: account.users.first.id.to_s,
        # workspace_id: '1',
        entity_type: 'Itil::Department',
        module_type: 'DepartmentConfiguration',
        flow_type: nil,
        config_set_id: nil,
        service_id: @service_rec.id
      }
      worker_args = { account_id: Account.current.id.to_s, records: [dependency_params.to_h.deep_stringify_keys], additional_meta: additional_meta }
      puts worker_args.inspect
      allow(SidekiqWorker).to receive(:enqueue).with(InstanceManagement::StoreDependenciesWorker, worker_args).and_return(true)
    end

    context 'when instance service mapping is not found' do
      before do
        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).and_return(nil)
      end
      it 'returns a failed response for instance_config' do
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping not found')
      end

      it 'returns a failed response for instance_config_dependency' do
        post :instance_config_dependency, params: dependency_params
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping not found')
      end

      it 'returns a failed response for bulk_instance_config' do
        valid_params_bulk[:user_id] = User.first.make_current.id
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping not found')
      end

      it 'returns a failed response for bulk_instance_config_dependency' do
        valid_dep_params_bulk[:user_id] = User.first.make_current.id
        bulk_config_dep_mock
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping not found')
      end
    end

    context 'when instance service mapping is inactive' do
      before do
        mapping = FactoryBot.build(:instance_service_module_mapping, status: 'inactive')
        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).and_return(mapping)
      end
      it 'returns a failed response for instance_config' do
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for instance_config_dependency' do
        post :instance_config_dependency, params: dependency_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for bulk_instance_config' do
        valid_params_bulk[:user_id] = User.first.make_current.id
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for bulk_instance_config_dependency' do
        valid_dep_params_bulk[:user_id] = User.first.make_current.id
        bulk_config_dep_mock
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end
    end

    context 'when instance service mapping is error' do
      before do
        mapping = FactoryBot.build(:instance_service_module_mapping, status: 'error')
        allow(InstanceServiceModuleMapping).to receive(:remote_modules).and_return(InstanceServiceModuleMapping)
        allow(InstanceServiceModuleMapping).to receive(:find_by).and_return(mapping)
      end

      it 'returns a failed response for instance_config' do
        post :instance_config, params: valid_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for instance_config_dependency' do
        post :instance_config_dependency, params: dependency_params
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for bulk_instance_config' do
        valid_params_bulk[:user_id] = User.first.make_current.id
        allow(controller).to receive(:pre_validate_records).and_return([valid_params_bulk[:records], []])
        allow(controller).to receive(:bulk_upsert_instance_config).and_return(true)
        post :bulk_instance_config, params: valid_params_bulk
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end

      it 'returns a failed response for bulk_instance_config_dependency' do
        valid_dep_params_bulk[:user_id] = User.first.make_current.id
        bulk_config_dep_mock
        post :bulk_instance_config_dependency, params: valid_dep_params_bulk
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Service module mapping is not active')
      end
    end
  end
end
