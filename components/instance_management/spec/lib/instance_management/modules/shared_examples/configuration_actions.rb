# frozen_string_literal: true
shared_examples_for :ConfigurationActions do |module_name: nil, _partial_status: true, _dependencies: true, global: true, versioning_enabled_module: false, delete_case: true, same_name_case: true, run_common_api_name_cases: true, increment_case: true, operation_context: :clone_account, skip_api_name_population: false, ws_preload: []|
  let(:module_handler) { "InstanceManagement::Modules::#{module_name}".constantize.new }
  let(:module_name) { module_name }
  let(:operation_context) { operation_context }
  let(:versioning_enabled_module) { versioning_enabled_module }
  let(:ws_preload) { ws_preload }
  before_all do
    @shared_current_user = @source_account.agents.first&.user || @source_account.system_user_from_cache

    @source_workspace = global ? @source_account.workspaces.includes(ws_preload).find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE) : @source_account.workspaces.includes(ws_preload).primary_workspace
    @target_workspace = global ? @target_account.workspaces.includes(ws_preload).find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE) : (@target_account.workspaces.includes(ws_preload).visible_ws_except_global_and_primary.first || @target_account.workspaces.includes(ws_preload).primary_workspace)
    @source_workspace.make_current
    @export_config_set = FactoryBot.create(:config_set, {
      name: "Account Clone Config - #{Faker::Lorem.characters(number: 15)}",
      operation_type: :export_set,
      target_account_id: @target_account.id,
      workspace_id: 1,
      target_instance_id: @target_account.cloned_instance.id
    })
    @import_config_set = FactoryBot.create(:config_set, {
      name: "#{@export_config_set.name} - #{Faker::Lorem.characters(number: 15)}",
      description: '',
      source_account_id: @source_account.id,
      operation_type: :import_set,
      linked_config_set_id: @export_config_set.id,
      workspace_id: 1,
      source_instance_id: @source_cloned_instance.id,
      target_instance_id: @target_account.cloned_instance.id
    })
    populate_api_names(module_name) unless skip_api_name_population
    puts "Running spec for #{module_name}"
  end

  before(:each) do |example|
    # Skip mocking for tests that compare export/import data
    # as it causes side effects like last_updated_user being set
    skip_user_mock = example.metadata[:skip_user_mock] ||
                     example.example_group.metadata[:skip_user_mock]

    unless skip_user_mock
      # Mock User.current for workflow operations and privilege checks
      # This is needed to prevent "undefined method 'id' for nil" errors in workflows
      # and to allow role assignments during account cloning
      allow(User).to receive(:current).and_return(@shared_current_user)
      allow(@shared_current_user).to receive(:privilege?).with(:manage_account).and_return(true) if @shared_current_user
      allow(@shared_current_user).to receive(:privilege?).and_call_original if @shared_current_user
    end
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
  end

  context "test successful cases#{global ? ' - global' : ''}", skip_user_mock: true do
    let(:sample_data) { successful_import_model }

    it 'should populate configuration' do
      # need to find a way to expect this. Have changed this is bulk population.
      populate_configuration = module_handler.safe_send(:populate_all_configuration)
      # expect(populate_configuration).not_to be_nil
    end

    it 'should check export hash attributes' do
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
      export_hash = module_handler.export(sample_data)
      expect(export_hash.keys - expected_keys).to eql([])
    end

    it 'should check no retry exception is raised in successful import in draft state for loaner case' do
      skip unless module_name == 'CatalogItemConfiguration'
      model = new_model_data_with_loaner_dependency
      model.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      module_handler.operation_context = InstanceManagement::ConfigSet.operation_contexts[operation_context]
      config_set_item, model_hash = model_hash_config_item(model)
      Thread.current[:sandbox_data_migration] = true
      expect do
        import_config_item_in_target(module_handler, config_set_item.entity_api_name, model_hash)
      end.to raise_error(InstanceManagement::Exceptions::DraftException)
      Thread.current[:sandbox_data_migration] = false
    end

    # it 'should compare keys between import/export' do
    #   export_hash = module_handler.export(sample_data)
    #   model_hash_backup = Marshal.load(Marshal.dump(export_hash))
    #   model_hash_config_item(sample_data)
    #   query = { module_type: module_name, workspace_api_name: @source_workspace.api_name }
    #   executable_config_items = @import_config_set.config_set_items.where(query).non_completed.order(id: :asc)
    #   record_by_api_name = module_handler.find_configs_by_api_names(executable_config_items.map(&:entity_api_name))
    #   _status, _imported_model_id, imported_model = module_handler.import(record_by_api_name[sample_data.api_name], sample_data.api_name, model_hash_backup)
    #   imported_hash = module_handler.export(imported_model)
    #   expect(export_hash.keys).to eql(imported_hash.keys)
    # end

    # it 'should update on reimport' do
    #   attribute, value = update_attribute_value
    #   model_hash = module_handler.export(sample_data)
    #   model_hash[attribute] = value
    #   model_hash_config_item(sample_data)
    #   query = { module_type: module_name, workspace_api_name: @source_workspace.api_name }
    #   executable_config_items = @import_config_set.config_set_items.where(query).non_completed.order(id: :asc)
    #   record_by_api_name = module_handler.find_configs_by_api_names(executable_config_items.map(&:entity_api_name))
    #   _status, _imported_model_id, imported_model = module_handler.import(record_by_api_name[sample_data.api_name], sample_data.api_name, model_hash)
    #   imported_model_hash = module_handler.export(imported_model)
    #   expect(imported_model_hash[attribute]).to eql(value)
    # end

    it 'should check instance configuration populate for new model create' do
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
      config = new_model_data_from_source
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: config.api_name, entity_type: config.class.name, entity_id: config.id)
      expect(instance_config).not_to be_nil
    end

    # it 'should check dependencies for the model' do
    #   Sidekiq::Testing.inline! do
    #     model = new_model_data_with_dependency if defined?(new_model_data_with_dependency)
    #     if model
    #       instance_config = Account.current.instance_configurations.find_by(entity_api_name: model.api_name, entity_type: model.class.name, entity_id: model.id)
    #       dependency_types = instance_config.dependent_configurations.collect(&:entity_type)
    #       Rails.logger.info("Model dependencies - #{dependency_types.inspect}")
    #       expect(dependency_types.uniq).to match_array(model_dependency_list.uniq)
    #     end
    #   end
    # end
  end
  
  if run_common_api_name_cases && !InstanceManagement::Constants::FORMSERV_CONFIGURATIONS.keys.include?(module_name)
    describe "Testing - api_name cases#{global ? ' - global' : ''}", skip_user_mock: true do

      # import should dump the values and shouldn't regenerate the api name for records

      it 'should create model with same name' do
        next unless same_name_case
        @source_account.make_current
        @source_workspace.make_current
        ActsAsTenant.current_tenant = @source_account
        source_name = defined?(mock_api_name) ? mock_api_name : Faker::Name.name
        model = model_for_api_name(source_name)
        expect(model.api_name).not_to be_nil
        if defined?(model_with_same_name)
          model_with_same_name(source_name)
        else
          model = model_for_api_name(source_name)
          expect(model&.id).to be_nil
        end
      end

      it 'Should delete and create the model to verify api_name' do
        next unless delete_case
        model = model_for_api_name
        api_name = model.api_name
        Account.current.users.first.make_current
        model.destroy
        api_name_attr = defined?(api_name_attribute) ? api_name_attribute : :name
        model_updated = model_for_api_name(model.safe_send(api_name_attr))
        if defined?(delete_error)
          delete_error(model_updated, api_name)
        else
          expect(model_updated.api_name).to eq(api_name)
        end
      end
    end
  end

  def import_config_item_in_target(module_handler, entity_api_name, model_hash)
    @target_account.make_current
    ActsAsTenant.current_tenant = @target_account
    @target_workspace.make_current
    record_by_api_name = module_handler.find_configs_by_api_names((@config_set_item&.entity_api_name || []))
    record = record_by_api_name.dig(entity_api_name) if record_by_api_name.present?
    @target_workspace.init_configuration_cache
    module_handler.import(record, entity_api_name, model_hash)
  ensure
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account
  end

  def model_hash_config_item(config)
    @config_set_item = FactoryBot.create(:config_set_item,
      config_set_id: @import_config_set.id,
      entity_api_name: config.api_name,
      module_type: module_name,
      entity_type: module_handler.scoper.try(:klass)&.try(:name) || '',
      title: config.try(:configuration_label) || config.try(:name) || config.try(:label) || config.try(:title),
      workspace_api_name: @source_workspace.api_name
    )
    model_hash = module_handler.export(config)
    return [@config_set_item, model_hash]
  end

  def modules_with_common_api_name_cases
    email_notification_modules = ["TicketEmailNotificationConfiguration", "ProblemEmailNotificationConfiguration", "ChangeEmailNotificationConfiguration", "ReleaseEmailNotificationConfiguration", "CmdbEmailNotificationConfiguration", "ContractEmailNotificationConfiguration", "TaskEmailNotificationConfiguration", "PurchaseOrderEmailNotificationConfiguration", "OncallSchedulingEmailNotificationConfiguration", "StatusPageEmailNotificationConfiguration", "ProjectEmailNotificationConfiguration", "FrProjectEmailNotificationConfiguration", "WorkspaceEmailNotificationConfiguration"]
    return true unless InstanceManagement::Constants::FORMSERV_CONFIGURATIONS.keys.include?(module_name) &&  email_notification_modules.include?(module_name)
  end

  private

  def populate_api_names(module_name)
    module_scope = "InstanceManagement::Modules::#{module_name}".constantize.new.scoper
    module_scope.each do |record|
      next if record.api_name.present?
      record.update(api_name: record.api_name_generator.call(record))
    end
  end
end
