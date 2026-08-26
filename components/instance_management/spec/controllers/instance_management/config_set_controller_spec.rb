# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.describe InstanceManagement::ConfigSetController, type: :controller, instance_management: true do
  routes { InstanceManagement::Engine.routes }
  before { setup }
  let(:account) { Account.current }
  let(:current_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }
  let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id }) }
  let(:valid_attributes) { attributes_for(:config_set) }
  let(:invalid_attributes) { attributes_for(:config_set, name: nil) }

  before do
    Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
    allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
    allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    Account.current.features.instance_management.create
    Account.current.features.instance_management_enable.create
    allow(controller).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_account).and_return(Account.current)
  end

  after(:each) do
    allow(controller).to receive(:check_privilege).and_return(false)
  end

  describe 'GET #index' do
    it 'renders the index view' do
      get :index, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET #show' do
    it 'renders the show view' do
      get :show, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(response).to have_http_status(:ok)
    end
  end

  # commenting this for now, will uncomment this in next PR.

  # describe 'POST #create' do
  #   context 'with valid attributes' do
  #     it 'creates a new config set and renders the show view' do
  #       workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
  #       allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
  #       allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
  #       post :create, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set: { target_instance_id: current_instance.id, name: 'test new', description: 'test new desc', operation_type: InstanceManagement::ConfigSet.operation_types[:export_set], source_instance_id: current_instance.id  } }
  #       expect(response).to have_http_status(:created)
  #     end
  #   end

  #   context 'with invalid attributes' do
  #     it 'does not create a new config set and renders the custom errors' do
  #       expect do
  #         post :create, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set: { target_instance_id: current_instance.id, name: '', description: 'test new desc', operation_type: InstanceManagement::ConfigSet.operation_types[:import_set], source_instance_id: current_instance.id } }
  #       end.not_to change(InstanceManagement::ConfigSet, :count)
  #       expect(response).to have_http_status(:bad_request)
  #       response_body = JSON.parse(response.body)
  #       expect(response_body['errors'].first['field']).to eq('name')
  #       expect(response_body['errors'].first['message']).to eq("Name can't be blank")
  #     end
  #   end
  # end

  describe 'POST #create' do
    context 'do not allow without playgod and primary workspace admin privilege' do
      it 'do not create the config set and return 403' do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(false)
        post :create, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set: { target_instance_id: current_instance.id, name: 'test new', description: 'test new desc', operation_type: InstanceManagement::ConfigSet.operation_types[:export_set], source_instance_id: current_instance.id  }, operation_context: 'workspace_migration' }
        expect(response).to have_http_status(403)
      end
      it 'create the config set and return 200' do
        workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(true)
        current_instance.update(status: 'completed') unless current_instance.status == 'completed'
        post :create, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set: { target_instance_id: current_instance.id, name: 'test new', description: 'test new desc', operation_type: InstanceManagement::ConfigSet.operation_types[:export_set], source_instance_id: current_instance.id}}
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end
      it 'create the config set and return 400' do
        workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(true)
        old_status = current_instance.status
        current_instance.update(status: InstanceManagement::ClonedInstance.statuses[:detached]) unless current_instance.status == InstanceManagement::ClonedInstance.statuses[:detached]
        post :create, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set: { target_instance_id: current_instance.id, name: 'test new', description: 'test new desc', operation_type: InstanceManagement::ConfigSet.operation_types[:export_set], source_instance_id: current_instance.id}}
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        current_instance.update(status: old_status)
      end
    end
  end

  describe 'PATCH #update' do
    context 'with valid attributes' do
      it 'updates the config set and renders the show view' do
        patch :update, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id, config_set: valid_attributes }
        config_set.reload
        expect(config_set.name).to eq(valid_attributes[:name])
        expect(response).to have_http_status(:ok)
      end

      it 'add instance configuraiton in the config set' do
        instance_configuration = FactoryBot.create(:instance_configuration)

        patch :update, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id, config_set: { name: 'Updated Title' }, added: [instance_configuration.id], removed: [] }
        expect(response).to have_http_status(:ok)
        expect(config_set.reload.name).to eq('Updated Title')
      end
    end

    context 'with invalid attributes' do
      it 'does not update the config set and renders the custom errors' do
        patch :update, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id, config_set: invalid_attributes }
        config_set.reload
        expect(config_set.name).not_to eq(invalid_attributes[:name])
        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'].first['field']).to eq('name')
        expect(response_body['errors'].first['message']).to eq("It should not be blank as this is a mandatory field")
      end
    end

    context 'do not allow without playgod and primary workspace admin privilege' do
      let(:ws_mig_config_set) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id, operation_context: 'workspace_migration' }) }
      it 'do not update the config set and return 403' do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_workspace, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(false)
        patch :update, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: ws_mig_config_set.id, config_set: { name: 'Updated Title' }}
        expect(response).to have_http_status(403)
      end
      it 'update the config set and return 200' do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_users, nil, options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}).and_return(true)
        patch :update, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: ws_mig_config_set.id, config_set: { name: 'Updated Title' }}
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

  end

  describe 'DELETE #destroy' do
    it 'destroys the config set and returns no content' do
      delete :destroy, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(InstanceManagement::ConfigSet.exists?(config_set.id)).to be_falsey
      expect(response).to have_http_status(:no_content)
    end
    end

  describe 'DELETE #delete_multiple' do
    let(:config_set_first) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id }) }
    let(:config_set_second) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id }) }

    it 'deletes multiple config sets' do
      delete :delete_multiple, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, ids: "#{config_set_first.id},#{config_set_second.id}" }
      expect(response).to have_http_status(:no_content)
      expect(InstanceManagement::ConfigSet.active.where(id: [config_set_first.id, config_set_second.id])).to be_empty
    end
  end

  describe 'GET #config_items_meta' do
    before do
      workspace = Account.current.workspaces.find_by(display_id: 1)
      workspace.make_current
      allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_admin_home_order, :ADMIN_HOME_ORDER).and_return(InstanceManagement::Constants.const_get(:ADMIN_HOME_ORDER))
    end

    let(:config_set_first) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id }) }

    let!(:config_set_item_first) do   FactoryBot.create(:config_set_item,   {
                                                                                config_set_id: config_set_first.id,
                                                                                entity_id: Faker::Number.number(digits: 2),
                                                                                entity_type: 'Helpdesk::SlaPolicy',
                                                                                entity_api_name: Faker::Lorem.word,
                                                                                module_type: 'ChangeSlaPolicyConfiguration',
                                                                                title: Faker::Name.name
                                                                              })
    end

    let!(:config_set_item_second) do   FactoryBot.create(:config_set_item,   {
                                                                                config_set_id: config_set_first.id,
                                                                                entity_id: Faker::Number.number(digits: 2),
                                                                                entity_type: 'Workspace',
                                                                                entity_api_name: Faker::Lorem.word,
                                                                                module_type: 'ProblemSlaPolicyConfiguration',
                                                                                title: Faker::Name.name
                                                                              })
    end

    let!(:config_set_item_third) do   FactoryBot.create(:config_set_item,   {
                                                                                config_set_id: config_set_first.id,
                                                                                entity_id: Faker::Number.number(digits: 2),
                                                                                entity_type: 'Workspace',
                                                                                entity_api_name: 'HR',
                                                                                module_type: 'WorkspaceConfiguration',
                                                                                title: 'HR'
                                                                              })
    end

    it 'returns config_items_meta' do
      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(response).to have_http_status(:ok)
    end

    it 'returns config_items_meta with user_fields config_set_item' do
      config_set_first = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id })
      FactoryBot.create(:config_set_item, { config_set_id: config_set_first.id, entity_id: Faker::Number.number(digits: 2), entity_type: 'ContactField', entity_api_name: 'first_name', module_type: 'UserFieldConfiguration', title: 'First Name' })
      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set_first.id }
      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)
      expect(response_body['config_set'].first['module_type']).to eq('UserFieldConfiguration')
    end

    it 'returns config set items meta with feature present' do
      # sample for feature requirement, ignore.
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      config_set_second = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id })
      FactoryBot.create(:config_set_item,   { config_set_id: config_set_second.id,
                                              entity_id: Faker::Number.number(digits: 2),
                                              entity_type: 'Sample',
                                              entity_api_name: Faker::Name.name,
                                              module_type: 'SampleConfiguration',
                                              title: Faker::Name.name
                                            })

      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, local: true, reorderable: true, features_required: [:instance_management] } })
      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set_second.id }
      expect(response).to have_http_status(:ok)
    end

    it 'includes module when flags_ignored is not provided (defaults to true)' do
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:instance_config_admin_home_order).and_return(['TestConfiguration'])
      config_set_test = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id })
      FactoryBot.create(:config_set_item, {
        config_set_id: config_set_test.id,
        entity_id: Faker::Number.number(digits: 2),
        entity_type: 'TestEntity',
        entity_api_name: 'test_entity',
        module_type: 'TestConfiguration',
        title: 'Test Configuration'
      })

      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:transform_feature_config).and_return({
        'TestConfiguration' => { global: true, local: true, reorderable: true }
      })

      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set_test.id }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['config_set'].first['module_type']).to eq('TestConfiguration')
    end

    it 'includes module when flags_ignored is true (flags are not enabled)' do
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:instance_config_admin_home_order).and_return(['TestConfiguration'])
      config_set_test = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id })
      FactoryBot.create(:config_set_item, {
        config_set_id: config_set_test.id,
        entity_id: Faker::Number.number(digits: 2),
        entity_type: 'TestEntity',
        entity_api_name: 'test_entity',
        module_type: 'TestConfiguration',
        title: 'Test Configuration'
      })

      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:transform_feature_config).and_return({
        'TestConfiguration' => { global: true, local: true, reorderable: true, flags_ignored: [:test_flag] }
      })
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:flags_ignored?).and_return(true)

      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set_test.id }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['config_set'].first['module_type']).to eq('TestConfiguration')
    end

    it 'excludes module when flags_ignored is false (any flag is enabled)' do
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:instance_config_admin_home_order).and_return(['TestConfiguration'])
      config_set_test = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id })
      FactoryBot.create(:config_set_item, {
        config_set_id: config_set_test.id,
        entity_id: Faker::Number.number(digits: 2),
        entity_type: 'TestEntity',
        entity_api_name: 'test_entity',
        module_type: 'TestConfiguration',
        title: 'Test Configuration'
      })

      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:transform_feature_config).and_return({
        'TestConfiguration' => { global: true, local: true, reorderable: true, flags_ignored: [:test_flag] }
      })
      allow_any_instance_of(InstanceManagement::ConfigSetController).to receive(:flags_ignored?).and_return(false)

      get :config_items_meta, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set_test.id }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['config_set']).to be_empty
    end
  end

  describe 'GET #config_set_items' do

    before do
      workspace = Account.current.workspaces.find_by(display_id: 1)
      workspace.make_current
      allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
    end

    let!(:config_set_item_first) do   FactoryBot.create(:config_set_item,   {
                                                                                config_set_id: config_set.id,
                                                                                entity_id: Faker::Number.number(digits: 2),
                                                                                entity_type: 'User',
                                                                                entity_api_name: 'sample_freshservice.com',
                                                                                module_type: 'UserConfiguration',
                                                                                title: 'sample'
                                                                              })
    end

    let!(:config_set_item_second) do   FactoryBot.create(:config_set_item,   {
                                                                                config_set_id: config_set.id,
                                                                                entity_id: Faker::Number.number(digits: 2),
                                                                                entity_type: 'Workspace',
                                                                                entity_api_name: 'HR',
                                                                                module_type: 'WorkspaceConfiguration',
                                                                                title: 'HR'
                                                                              })
    end

    it 'returns config set items with module_type filter' do
      get :config_set_items, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id, module_type: 'UserConfiguration' }
      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['config_set_items'].length).to eq(1)
    end

    it 'returns config set items' do
      get :config_set_items, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['config_set_items'].length).to eq(2)
    end
  end

  describe 'POST #selective_sync' do
    it 'enqueues the selective sync worker' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        InstanceManagement::SelectiveSyncWorker,
        {account_id: Account.current.id,
        config_set_id: config_set.id,
        user_api_name: @agent.api_name}
      )
      post :selective_sync, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(response).to have_http_status(:no_content)
    end

    it 'validates target_account with invalid details' do
      allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_account_id).and_return(nil)
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:cloned_account_id).and_return(nil)
      post :selective_sync, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      expect(response).to have_http_status(:bad_request)
    end

    it 'validates target_account with invalid details' do
      @agent.make_current
      InstanceManagement::TargetAccountValidator.new(config_set, { source_user_email_api_name: User.current.api_name, source_workspace_mode: Account.current.multi_workspace_mode? }).validate_target_account
    end
  end

  describe 'GET #sync_history' do
    let!(:synced_config_set) { FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: current_instance.id }) }
    let!(:not_initiated_config_set) { FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: current_instance.id }) }

    it 'returns synced config sets history' do
      get :sync_history, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'Parallel Sync' do
    context 'when sync is in progress' do
      before do
        allow(controller).to receive(:validate_target_account).and_return(true)
        config_set.status = 'initiated'
        config_set.save
      end

      it 'adds an error to the item' do
        FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, status: 'initiated', target_instance_id: current_instance.id })
        post :selective_sync, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      end
    end

    context 'when no sync is in progress' do
      before do
        @agent.make_current
        allow(User).to receive(:current).and_return(@agent)
        allow(controller).to receive(:validate_target_account).and_return(true)
        allow(InstanceManagement::ConfigSet).to receive(:status).and_return('not_initiated')
        config_set.status = 'not_initiated'
        config_set.save
      end

      it 'does not add an error to the item' do
        post :selective_sync, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: config_set.id }
      end
    end
  end
end
