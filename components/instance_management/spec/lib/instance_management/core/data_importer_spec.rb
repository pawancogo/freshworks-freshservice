# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe InstanceManagement::Core::DataImporter, instance_management: true do
  include InstanceManagement::Core::Helpers::StorageHelper

  describe 'Data Importer' do
    before do
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:global_configurations, :GLOBAL_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:GLOBAL_CONFIGURATIONS))
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:local_configurations, :LOCAL_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:LOCAL_CONFIGURATIONS))
    end

    it 'should check importer for specic config set with workspace_id' do
      temp_acc = Account.current
      @target_account.make_current
      export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]})
      InstanceManagement::Core::DataExporter.new(target_account_id: @target_account.id, config_set: export_set).perform
      config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, linked_config_set_id: export_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry
      primary_workspace = @target_account.workspaces.create({ name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      primary_workspace.save
      Workspace.primary_workspace.groups.each { |g| g.safe_send(:populate_configuration) }
      expect(config_set.status).to eql('completed')
    ensure
      temp_acc.make_current
    end

    it 'should check importer for specic config set without workspace_id' do
      temp_acc = Account.current
      @target_account.make_current
      export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      InstanceManagement::Core::DataExporter.new(target_account_id: @target_account.id, config_set: export_set).perform
      config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, linked_config_set_id: export_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry
      primary_workspace = @target_account.workspaces.create({ name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })
      primary_workspace.save
      Workspace.primary_workspace.groups.each { |g| g.safe_send(:populate_configuration) }
      expect(config_set.status).to eql('completed')
    ensure
      temp_acc.make_current
    end

    it 'should multipass config_set in case of partially completed item in config set' do
      temp_acc = Account.current
      workspace = temp_acc.workspaces.create({ name: 'HR', account_id: temp_acc.id, state: Workspace::WORKSPACE_STATE[:active], primary: 3, api_name: 'HR'})
      workspace.save
      bo = temp_acc.business_objects.build({ account_id: temp_acc.id, title: 'bo_1', workspace_id: 2 })
      bo.lego_entity_id = Faker::Number.number(digits: 4).to_i
      bo.save
      InstanceManagement::ClonedInstance.where(source_account_id: temp_acc.id, cloned_account_id: @target_account.id).presence || FactoryBot.create(:cloned_instance, source_account_id: temp_acc.id, cloned_account_id: @target_account.id)
      @target_account.make_current
      export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id })
      FactoryBot.create(:config_set_item,   {
        config_set_id: export_set.id,
        entity_id: workspace.id || Faker::Number.number(digits: 2),
        entity_type: workspace.class.name,
        entity_api_name: workspace.api_name || 'HR',
        module_type: 'WorkspaceConfiguration',
        title: 'workspace.name'
      })

      InstanceManagement::Core::DataExporter.new(target_account_id: @target_account.id, config_set: export_set).perform
      config_set = FactoryBot.create(:config_set, { workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, linked_config_set_id: export_set.id })
      FactoryBot.create(:config_set_item,   {
        config_set_id: config_set.id,
        entity_id: bo.id || Faker::Number.number(digits: 2),
        entity_type: bo.class.name,
        entity_api_name: bo.api_name || 'bo_1',
        module_type: 'BusinessObjectConfiguration',
        title: 'business_object.name',
        status: :not_processed,
        workspace_api_name: temp_acc.workspaces.primary_workspace.api_name
      })
      import_obj = InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name)
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:status).and_return(:partially_completed)
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return("")
      FactoryBot.create(:config_set_item,   {
        config_set_id: config_set.id,
        entity_id: workspace.id || Faker::Number.number(digits: 2),
        entity_type: workspace.class.name,
        entity_api_name: workspace.api_name || 'HR',
        module_type: 'WorkspaceConfiguration',
        title: 'workspace.name',
        status: :partially_completed
      })

      import_obj.perform_with_retry
      expect(config_set.status).to eql('failed')
    ensure
      temp_acc.make_current
    end

    it 'should test fetch_config_set_module_hash_local' do
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:read_local).and_return(true)
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:download_dump_and_extract).and_return(true)
      export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      config_set = FactoryBot.create(:config_set, { workspace_id:  Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, linked_config_set_id: export_set.id })
      bo = @source_account.business_objects.build({ account_id: @source_account.id, title: 'bo_1', workspace_id: 2 })
      bo.lego_entity_id = Faker::Number.number(digits: 4).to_i
      bo.save
      FactoryBot.create(:config_set_item,   {
        config_set_id: config_set.id,
        entity_id: bo.id || Faker::Number.number(digits: 2),
        entity_type: bo.class.name,
        entity_api_name: bo.api_name || 'bo_1',
        module_type: 'BusinessObjectConfiguration',
        title: 'business_object.name',
        status: :not_processed,
        workspace_api_name: @source_account.workspaces.primary_workspace.api_name
      })

      config_set_item = config_set.config_set_items.first
      data_importer = InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync])

      expect(data_importer.fetch_config_set_module_hash_local(config_set_item)).to eq(true)
    end

    it 'should check exception handling' do
      InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', :global, :UserConfiguration, :rachel)
      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::CustomRetryException)
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({ title: 'BO' }.to_json)
      temp_acc = Account.current
      @target_account.make_current
      export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      InstanceManagement::Core::DataExporter.new(target_account_id: @target_account.id, config_set: export_set).perform
      config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, linked_config_set_id: export_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
      FactoryBot.create(:config_set_item,   {
        config_set_id: config_set.id,
        entity_id: Faker::Number.number(digits: 2),
        entity_type: 'Itil::BusinessObject',
        entity_api_name: 'bo_1',
        module_type: 'BusinessObjectConfiguration',
        title: 'business_object.name',
        status: :not_processed,
        workspace_api_name: temp_acc.workspaces.primary_workspace.api_name
      })

      FactoryBot.create(:config_set_item,   {
        config_set_id: config_set.id,
        entity_id: Faker::Number.number(digits: 2),
        entity_type: 'Helpdesk::TicketField',
        entity_api_name: 'field',
        module_type: 'TicketFieldConfiguration',
        title: 'ticket_field.name',
        status: :not_processed,
        workspace_api_name: temp_acc.workspaces.primary_workspace.api_name
      })
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::DraftException)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::MissingDependencyException)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::ImportValidationException)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(StandardError)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(IOError)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::TicketFieldConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::NameTakenException)
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry

      allow_any_instance_of(InstanceManagement::Modules::BusinessObjectConfiguration).to receive(:import).and_raise(InstanceManagement::Exceptions::NestedLevelConflictException.new('nested level conflict'))
      temp_acc = Account.current
      @target_account.make_current
      InstanceManagement::Core::DataImporter.new(config_set: config_set, export_config_set: export_set, source_account_id: @source_account.id, config_set_path: config_set.export_path, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]).perform_with_retry
    ensure
      temp_acc.make_current
    end

    it 'should not fail when configuration post_import_changes throws' do
      klass = Class.new(::InstanceManagement::Core::DataImporter) do
        def initialize; end
      end
      test_instance = klass.new
      pws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      cs = InstanceManagement::ConfigSet.new
      allow(test_instance).to receive(:config_set).and_return(cs)
      allow(test_instance).to receive(:query_params).and_return({})
      allow(cs).to receive(:config_set_items).and_return(InstanceManagement::ConfigSetItem.none)
      allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:post_import_changes).and_raise(StandardError)

      expect(::Utils::TaggedLogger).to receive(:info).at_least(2).times

      test_instance.safe_send(:import_module_configurations, pws, 'UserConfiguration', false)
    end
  end

  describe '#save_process_status' do
    let(:config_set) do
      FactoryBot.create(:config_set, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync])
    end
    let(:config_set_item) do
      FactoryBot.create(:config_set_item, config_set_id: config_set.id, module_type: 'DepartmentConfiguration', entity_api_name: 'dept_1', title: 'Dept 1', workspace_api_name: @source_account.workspaces.primary_workspace.api_name, status: :not_processed)
    end
    let(:start_time) { Time.zone.now - 1.minute }

    it 'removes unresolved_dependencies from options and logs when im_remove_unresolved_dependencies? is true' do
      @source_account.make_current
      allow(Account.current).to receive(:im_remove_unresolved_dependencies?).and_return(true)
      allow(Rails.logger).to receive(:info).and_call_original

      klass = Class.new(InstanceManagement::Core::DataImporter) { def initialize; end }
      importer = klass.new
      unresolved = { 'missing_entities' => ['ent1'] }
      options = { validation_message: :sync_success, unresolved_dependencies: unresolved }

      importer.send(:save_process_status, config_set_item, :completed, start_time, options)

      expect(Rails.logger).to have_received(:info).with(/Removing unresolved dependencies/)
      expect(options).not_to have_key(:unresolved_dependencies)
      expect(config_set_item.reload.unresolved_dependencies).to be_nil
    end

    it 'keeps unresolved_dependencies in options and persists them when im_remove_unresolved_dependencies? is false' do
      @source_account.make_current
      allow(Account.current).to receive(:im_remove_unresolved_dependencies?).and_return(false)
      allow(Rails.logger).to receive(:info).and_call_original

      klass = Class.new(InstanceManagement::Core::DataImporter) { def initialize; end }
      importer = klass.new
      unresolved = { 'missing_entities' => ['ent1'] }
      options = { validation_message: :sync_success, unresolved_dependencies: unresolved }

      importer.send(:save_process_status, config_set_item, :completed, start_time, options)

      expect(Rails.logger).not_to have_received(:info).with(/Removing unresolved dependencies/)
      expect(options[:unresolved_dependencies]).to eq(unresolved)
      expect(config_set_item.reload.unresolved_dependencies).to eq(unresolved)
    end
  end

  describe 'Data Importer for remote modules' do
    let(:global_config) { { 'DepartmentConfiguration' => { global: true, remote: true }, 'UserConfiguration' => { global: true }, 'AssetTypeConfiguration' => { global: true, intra_dependent: true, has_dependency: true, multipass_max: 5 } } }
    let(:local_config) { { 'AgentGroupConfiguration' => { local: true } } }

    before_all do
      Account.current.enable_er_sandbox_sdk!
      setup_instance_service_and_mapping
    end

    before do
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return(global_config.merge(local_config))
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_global_module_order).and_return(global_config)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return(local_config)
      allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:download_dump_and_extract).and_return(true)
    end

    after(:all) do
      Account.current.clear_er_sandbox_sdk!
    end
    context 'Import Modules successfully' do
      it 'data importer for global modules' do
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({dummy_key: 'test_value'}.to_json)
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('completed')
      end
      it 'data importer for global modules with intra dependency' do
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({dummy_key: 'test_value'}.to_json)
        test_model = Cmdb::CiType.sort_by_ancestry(Account.current.ci_types.arrange(order: :ref_id)).last
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: test_model.id, entity_type: 'Cmdb::CiType', entity_api_name: test_model.api_name, module_type: 'AssetTypeConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::AssetTypeConfiguration).to receive(:import).and_return(:completed, test_model.id, test_model, {})
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('completed')
      end
      it 'data importer for local modules' do
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({dummy_key: 'test_value'}.to_json)
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'AgentGroup', entity_api_name: Account.current.groups.first.api_name, module_type: 'AgentGroupConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 2).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::AgentGroupConfiguration).to receive(:import).and_return(:completed, Account.current.groups.first.id, Account.current.groups.first, {})
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('completed')
      end
      it 'data importer for remote modules' do
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({dummy_key: 'test_value'}.to_json)
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:import_batch).and_return({ import_response: { Account.current.departments.first.api_name => { status: 1 } }, unresolved_dependencies: {} })
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('completed')
      end
      it 'data importer for remote modules partially completed' do
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_config_set_module_hash_local).and_return({dummy_key: 'test_value'}.to_json)
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:import_batch).and_return({ import_response: { Account.current.departments.first.api_name => { status: 4 } }, unresolved_dependencies: {} })
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('partially_completed')
        expect(config_set_items.reload.validation_message).to eq('partially_completed')
      end
      it 'fetch data from storage for remote modules' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_item = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        base_path = "#{config_set_item.config_set.export_path}/#{config_set_item.workspace_api_name}/remote/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
        expect(import_worker).to receive(:read_local).with(base_path).and_return({ dummy_key: 'test_value' }.to_json)
        import_worker.fetch_config_set_module_hash(config_set_item, true)
      end
      it 'fetch data from storage for remote modules' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_item = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        base_path = "#{config_set_item.config_set.path}/#{config_set_item.workspace_api_name}/remote/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
        expect(import_worker).to receive(:read_local).with(base_path).and_return({ dummy_key: 'test_value' }.to_json)
        import_worker.fetch_config_set_module_hash_local(config_set_item, true)
      end
      it 'fetch data from storage for remote modules' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_item = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        base_path = "#{config_set_item.config_set.export_path}/#{config_set_item.workspace_api_name}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
        expect(import_worker).to receive(:read_local).with(base_path).and_return({ dummy_key: 'test_value' }.to_json)
        import_worker.fetch_config_set_module_hash(config_set_item, false)
      end
      it 'fetch data from storage for remote modules' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_item = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.departments.first.id, entity_type: 'Itil::Department', entity_api_name: Account.current.departments.first.api_name, module_type: 'DepartmentConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        base_path = "#{config_set_item.config_set.path}/#{config_set_item.workspace_api_name}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
        expect(import_worker).to receive(:read_local).with(base_path).and_return({ dummy_key: 'test_value' }.to_json)
        import_worker.fetch_config_set_module_hash_local(config_set_item, false)
      end
    end

    context 'Import Modules failed' do
      it 'exception in perform' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow(import_worker).to receive(:perform).and_raise(ActiveRecord::RecordInvalid)
        expect(Rails.logger).to receive(:error).at_least(2).times
        import_worker.perform_with_retry
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::CustomRetryException)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('partially_completed')
        expect(config_set_items.reload.validation_message).to eq('partially_completed')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::DraftException)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('completed')
        expect(config_set_items.reload.validation_message).to eq('saved_as_draft')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::MissingDependencyException)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('system_failed')
        expect(config_set_items.reload.validation_message).to eq('partially_completed')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::ImportValidationException)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('validation_failed')
        expect(config_set_items.reload.validation_message).to eq('Instancemanagement::exceptions::importvalidationexception')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(ActiveRecord::RecordInvalid)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('validation_failed')
        expect(config_set_items.reload.validation_message).to eq('Record invalid')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(ActiveRecord::RecordNotUnique)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('validation_failed')
        expect(config_set_items.reload.validation_message).to eq(I18n.t("activerecord.errors.models.instance_management/config_set.name_taken_error"))
      end
      it 'data importer for global modules failed with nested level conflict (from fetch_model_hash)' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::NestedLevelConflictException.new('nested level conflict'))
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('partially_completed')
        expect(config_set_items.reload.validation_message).to eq('Nested level conflict')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(InstanceManagement::Exceptions::NameTakenException)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('validation_failed')
        expect(config_set_items.reload.validation_message).to eq(I18n.t("activerecord.errors.models.instance_management/config_set.name_taken_error"))
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(StandardError)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('system_failed')
        expect(config_set_items.reload.validation_message).to eq('system_failed')
      end
      it 'data importer for global modules failed' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        config_set_items = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: Account.current.users.first.id, entity_type: 'User', entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', title: Faker::Name.name, workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:import).and_return(:completed, Account.current.users.first.id, Account.current.users.first, {})
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_model_hash).and_raise(ArgumentError)
        import_worker.perform_with_retry
        expect(config_set_items.reload.status).to eq('system_failed')
        expect(config_set_items.reload.validation_message).to eq('system_failed')
      end
      it 'data importer for remote modules handles StandardError in batch processing' do
        config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] })
        workspace = Account.current.workspaces.find_by(display_id: 1)
        dept1 = Account.current.departments.first
        dept2 = Account.current.departments.second || Account.current.departments.create!(name: 'Test Dept 2', account_id: Account.current.id, workspace_id: workspace.id)
        config_set_item1 = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: dept1.id, entity_type: 'Itil::Department', entity_api_name: dept1.api_name, module_type: 'DepartmentConfiguration', title: dept1.name, workspace_api_name: workspace.api_name, status: :not_processed })
        config_set_item2 = FactoryBot.create(:config_set_item, { config_set_id: config_set.id, entity_id: dept2.id, entity_type: 'Itil::Department', entity_api_name: dept2.api_name, module_type: 'DepartmentConfiguration', title: dept2.name, workspace_api_name: workspace.api_name, status: :not_processed })
        import_worker = described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set })
        error_message = 'Remote batch processing failed'
        allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:fetch_import_data_arr).and_raise(StandardError.new(error_message))
        expect(Rails.logger).to receive(:error).at_least(:once)
        import_worker.perform_with_retry
        expect(config_set_item1.reload.status).to eq('system_failed')
        expect(config_set_item1.reload.validation_message).to eq('system_failed')
        expect(config_set_item1.reload.import_exceptions).to match(/Remote import batch failed for DepartmentConfiguration in workspace #{workspace.api_name}: #{error_message}/)
        expect(config_set_item2.reload.status).to eq('system_failed')
        expect(config_set_item2.reload.validation_message).to eq('system_failed')
        expect(config_set_item2.reload.import_exceptions).to match(/Remote import batch failed for DepartmentConfiguration in workspace #{workspace.api_name}: #{error_message}/)
      end
    end

    context 'retry_block' do
      let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync] }) }
      let(:importer) { described_class.new({ source_account_id: @source_account.id, target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_name: config_set.name, config_set_description: config_set.description, config_set_path: config_set.export_path, workspace_api_name: config_set.workspace.api_name, export_config_set_id: config_set.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync], config_set: config_set }) }
      before do
        allow(importer).to receive(:download_dump_and_extract).and_return(true)
        allow(importer).to receive(:process_paritially_completed_items).and_return(true)
        allow(importer).to receive(:update_config_set_status).and_return(true)
        allow(importer).to receive(:cleanup_dump_files).and_return(true)
        allow(importer).to receive(:cleanup_all_configuration_cache).and_return(true)
      end
      it 'should retry the block since retry_needed true' do
        expect(importer).to receive(:perform).at_least(2).times
        allow(importer).to receive(:perform).and_return(true)
        allow(importer).to receive(:retry_needed?).and_return(true)
        importer.perform_with_retry
      end
      it 'should retry the block since retry_needed false' do
        expect(importer).to receive(:perform).at_least(1).times
        allow(importer).to receive(:perform).and_return(true)
        allow(importer).to receive(:retry_needed?).and_return(false)
        importer.perform_with_retry
      end
      it 'should retry the block since exception' do
        expect(importer).to receive(:perform).at_least(1).times
        allow(importer).to receive(:perform).and_return(true)
        allow(importer).to receive(:retry_needed?).and_raise(StandardError)
        importer.perform_with_retry
      end
    end

    context 'Sidekiq shutdown handling in perform_with_retry' do
      let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id }) }
      let(:importer) do
        described_class.new({
          source_account_id: @source_account.id,
          target_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          config_set_name: config_set.name,
          config_set_description: config_set.description,
          config_set_path: config_set.export_path,
          workspace_api_name: config_set.workspace.api_name,
          export_config_set_id: config_set.id,
          config_set: config_set
        })
      end

      before do
        allow(::Utils::TaggedLogger).to receive(:info)
        allow(importer).to receive(:cleanup_dump_files)
        allow(importer).to receive(:cleanup_all_configuration_cache)
        allow(importer).to receive(:process_paritially_completed_items)
        allow(importer).to receive(:update_config_set_status)
      end

      context 'when Sidekiq::Shutdown occurs during perform' do
        before do
          allow(importer).to receive(:perform).and_raise(Sidekiq::Shutdown)
        end

        it 'logs the shutdown event with config_set id' do
          expect(::Utils::TaggedLogger).to receive(:info).with(
            "message = Sidekiq shutdown occurred, config_set_id: #{config_set.id}",
            'SidekiqShutdown'
          )

          importer.perform_with_retry
        end

        it 'does not call cleanup methods' do
          expect(importer).not_to receive(:cleanup_dump_files)
          expect(importer).not_to receive(:cleanup_all_configuration_cache)

          importer.perform_with_retry
        end

        it 'does not process partially completed items' do
          expect(importer).not_to receive(:process_paritially_completed_items)

          importer.perform_with_retry
        end

        it 'does not update config set status' do
          expect(importer).not_to receive(:update_config_set_status)

          importer.perform_with_retry
        end

        it 'returns nil' do
          expect(importer.perform_with_retry).to be_nil
        end
      end

      context 'when Sidekiq::Shutdown occurs during retry' do
        it 'handles shutdown on subsequent retry attempts' do
          call_count = 0
          allow(importer).to receive(:perform) do
            call_count += 1
            raise Sidekiq::Shutdown if call_count > 1
          end
          allow(importer).to receive(:retry_needed?).and_return(true)

          expect(::Utils::TaggedLogger).to receive(:info).with(
            "message = Sidekiq shutdown occurred, config_set_id: #{config_set.id}",
            'SidekiqShutdown'
          )

          importer.perform_with_retry
        end
      end

      context 'when other exceptions occur' do
        before do
          allow(importer).to receive(:perform).and_raise(StandardError.new('Some error'))
          # Ensure retry mechanism doesn't swallow the error
          allow(importer).to receive(:retry_block).and_raise(StandardError.new('Some error'))
        end

        it 'calls cleanup methods' do
          expect(importer).to receive(:cleanup_dump_files).with(config_set)
          expect(importer).to receive(:cleanup_all_configuration_cache)

          expect { importer.perform_with_retry }.to raise_error(StandardError, 'Some error')
        end

        it 'does not log Sidekiq shutdown message' do
          expect(::Utils::TaggedLogger).not_to receive(:info).with(
            anything,
            'SidekiqShutdown'
          )

          expect { importer.perform_with_retry }.to raise_error(StandardError, 'Some error')
        end
      end

      context 'when config_set is cloning account' do
        before do
          allow(config_set).to receive(:clone_account?).and_return(true)
          allow(importer).to receive(:target_instance).and_return(double('Instance', account_created!: true))
        end

        it 'marks account as created unless shutdown occurs' do
          allow(importer).to receive(:perform)
          expect(importer.target_instance).to receive(:account_created!)

          importer.perform_with_retry
        end

        it 'does not mark account as created when shutdown occurs' do
          allow(importer).to receive(:perform).and_raise(Sidekiq::Shutdown)
          expect(importer.target_instance).not_to receive(:account_created!)

          importer.perform_with_retry
        end
      end
    end
  end

  def setup_instance_service_and_mapping
    @instance_service = InstanceService.find_by(name: 'RemoteService') || InstanceService.create!(
      name: 'RemoteService', host_url: Faker::Internet.url, verified: true, is_remote: true
    )

    module_mapping_args = {
      instance_service_id: @instance_service.id,
      module_name: 'Itil::Department',
      module_config_name: 'DepartmentConfiguration',
      module_config_data: { global: true, has_dependency: true },
      status: 3
    }

    @instance_service_module_mapping = InstanceServiceModuleMapping.find_by(
      module_config_name: 'DepartmentConfiguration'
    ) || InstanceServiceModuleMapping.create!(module_mapping_args)
  end
end
