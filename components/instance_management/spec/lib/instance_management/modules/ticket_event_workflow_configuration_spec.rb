# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketEventWorkflowConfiguration, instance_management: true do
  include TicketHelper
  include WorkspaceHelper
  include WorkflowsHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsTestHelper
  include CredentialsHelper
  include BusinessCalendarsHelper

  before(:each) do
    @account = @source_account
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
    allow(User).to receive(:current).and_return(@agent)
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'TicketEventWorkflowConfiguration', _partial_status: false, _dependencies: false, global: true, versioning_enabled_module: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
  end

  it 'Should trasform and resolve multiselect fields' do
    # transform
    field = create_multiselect_dropdown_field
    obj = TicketEventWorkflowTransformer.new
    allow(obj).to receive(:fields_list).and_return([field])
    api_name = obj.transform_field_value(field.picklist_values.first.display_id, field.api_name)
    expect(api_name).to eq(field.picklist_values.first.api_name)

    # resolve
    obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(obj).to receive(:fields_list).and_return([field])
    res = obj.resolve_field_value(api_name, field.api_name)
    expect(res).to eq(field.picklist_values.first.display_id)
    allow(obj).to receive(:resolve).and_return('test')
    res = obj.resolve_field_value(api_name, field.api_name)
    expect(res).to eq('test')
  end

  it 'should resolve sr nested field' do
    create_dropdown_field({ account: Account.current, workspace_id: Workspace.current.display_id }).name
    create_custom_text_field(options: {account: Account.current, workspace_id: Workspace.current.display_id }).name
    create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id })
    clear_all_ws_ticket_field_cache(Account.current)

    category = create_service_category(nil, workspace_id: Workspace.current.display_id)
    service_item_with_nested_fields = create_service_item_with_custom_nested_fields(category.id, {workspace_id: Workspace.current.display_id })

    model_hash = {
                    "name": "sec_auto_dependent",
                    "operator": "is",
                    "field_type": "nested_field",
                    "value": "#{service_item_with_nested_fields.fields.first.safe_send(:im_api_name)}",
                    "rule_type": "nested_rule",
                    "nested_rules": [
                        {
                            "name": "#{service_item_with_nested_fields.fields.first.safe_send(:im_api_name)}",
                            "value": "",
                            "column_name": "#{service_item_with_nested_fields.fields.first.safe_send(:im_api_name)}"
                        },
                        {
                            "name": "#{service_item_with_nested_fields.fields.last.safe_send(:im_api_name)}",
                            "value": "",
                            "column_name": "#{service_item_with_nested_fields.fields.last.safe_send(:im_api_name)}"
                        }
                    ],
                    "parent_value": "service_request_fields",
                    "item_id": service_item_with_nested_fields.safe_send(:api_name),
                    "field_id": "#{service_item_with_nested_fields.fields.first.safe_send(:im_api_name)}",
                    "nested_label": "Service Request Fields.firstlevel240628160428"
                  }

    handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    handler.resolve_reader_sr_placeholder(model_hash)
  end

  it 'should resolve remove bo_api_name key for reader node' do
    model_hash = {
                  label: 'test field is test', wf_node: 60001,
                  data: { all: [{
                                  "name": "name",
                                  "operator": "is",
                                  "parent_value": "requester_fields",
                                  "value": "name"
                                }],
                          evaluate_on: 67,
                          evaluate_type: 'custom_objects',
                          bo_api_name: 'co',
                          order_by: 'ASC',
                          sort_by: 'bo_created_at',
                          label_id: '1'
                        }
                  }

    handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    handler.resolve_reader_node(model_hash)
    expect(model_hash[:data][:bo_api_name]).to be_nil
  end

  it 'Should resolve service item name for Generate Document Action' do
    handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(handler).to receive(:resolve).with(:CatalogItemConfiguration, 'Test Service Item').and_return('123')
    res = handler.resolve_value_from_api_name('Test Service Item', :generate_document, false)
    expect(res).to eq('123')
  end

  it 'Should return exported type for it template ws' do
    Account.current.workspaces.find_by(display_id: 2).make_current
    handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(handler).to receive(:workspace_config_migration?).and_return(true)
    handler.resolve_value_from_api_name('Incident', 'type', false)
    res = handler.resolve_value_from_api_name('Incident', 'ticket_type', false)
    expect(res).to eq('Incident')
    allow(handler).to receive(:workspace_config_migration?).and_return(false)
    res = handler.resolve_value_from_api_name('Incident', 'ticket_type', false)
    expect(res).to eq('Incident')
  ensure
    Workspace.reset_current
  end

  context 'itam entities in reader node' do
   
    context 'native itam' do
      
      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'should transform and resolve reader node with asset entity' do
        node_hash = {
                      data: { all: [{ name: 'ci_type_id',
                                      operator: 'is',
                                      value: '45',
                                      lookup_type: 'ci_types' }],
                              evaluate_on: 'asset_fields',
                              order_by: 'DESC',
                              sort_by: 'created_at',
                              evaluate_type: 'assets',
                              label_id: '1' },
                      label: 'Read from assets',
                      wf_node: 60001 }
        obj = TicketEventWorkflowTransformer.new
        obj.node_context_data = {}
        expect(obj).to receive(:transform_itam_fields).with(node_hash)
        node_hash = obj.transform_reader_node(node_hash)
        resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
        expect(resolve_obj).to receive(:resolve_itam_fields).with(node_hash)
        node_hash = resolve_obj.resolve_reader_node(node_hash)
      end

    end

    context 'advanced itam' do
      
      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'should transform and resolve reader node with inventory assets' do
        node_hash = {
                      data: { all: [{ name: 'asset_type_id',
                                      operator: 'is',
                                      value: '45',
                                      lookup_type: 'asset_types' }],
                              evaluate_on: 'inventory_asset_fields',
                              order_by: 'DESC',
                              sort_by: 'created_at',
                              evaluate_type: 'inventory_assets',
                              label_id: '1' },
                      label: 'Read from inventory assets',
                      wf_node: 60001 }
        obj = TicketEventWorkflowTransformer.new
        obj.node_context_data = {}
        expect(obj).to receive(:transform_itam_fields).with(node_hash)
        node_hash = obj.transform_reader_node(node_hash)
        resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
        expect(resolve_obj).to receive(:resolve_itam_fields).with(node_hash)
        node_hash = resolve_obj.resolve_reader_node(node_hash)
      end

      it 'should not transform and resolve itam fields with evaluate type is not an itam property' do
        node_hash = {
                      data: { all: [{ name: 'test',
                                      operator: 'is',
                                      value: '45',
                                    }],
                              evaluate_on: 'service_items',
                              order_by: 'DESC',
                              sort_by: 'created_at',
                              evaluate_type: 'service_items',
                              label_id: '1' },
                      label: 'Read from service_items',
                      wf_node: 60001 }
        obj = TicketEventWorkflowTransformer.new
        obj.node_context_data = {}
        expect(obj).not_to receive(:transform_itam_fields).with(node_hash)
        node_hash = obj.transform_reader_node(node_hash)
        resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
        expect(resolve_obj).not_to receive(:resolve_itam_fields).with(node_hash)
        node_hash = resolve_obj.resolve_reader_node(node_hash)
      end

    end

  end

  describe '#workspace field in condition' do
    it 'should export and import workspace field successfully' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = Account.current.workspaces.visible.collect(&:display_id)
      workflow_hash = {
        name: Faker::Name.name, description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        workspace_id: 1,
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                   flow: { 1 => 20001, 20001 => {1 => 40001} }, label: 'State impact',
                   workspace_id: 1,
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'workspace_id', 'includes_any', workspace_ids, 'ws condition'),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)
      obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      res = obj.export(wf)
      api_name = wf.api_name
      wf.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      wf = Account.current.workflows.find_by(api_name: api_name)
      expect(wf.present?).to be_eql(true)
    ensure
      @prev_ws.make_current
    end

    it 'should export and import workspace field will fail if workspace not present in target' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = [rand(20..100)]
      workflow_hash = {
        name: Faker::Name.name, description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        workspace_id: 1,
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                   flow: { 1 => 20001, 20001 => {1 => 40001} }, label: 'State impact',
                   workspace_id: 1,
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'workspace_id', 'includes_any', workspace_ids, 'ws condition'),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)
      obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      res = obj.export(wf)
      api_name = wf.api_name
      wf.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      wf = Account.current.workflows.find_by(api_name: api_name)
      expect(wf.present?).to be_eql(true)
    ensure
      @prev_ws.make_current
    end
  end

  context 'Workflow Activation/Deactivation IM handling' do
    it 'should validate activation-deactivation information' do
      workflow = create_workflow(Workflow::STATES[:draft], 1)
      activated_at = Time.zone.now - 1.day
      deactivated_at = Time.zone.now
      workflow.activated_at = activated_at
      workflow.deactivated_at = deactivated_at
      workflow.activated_by = 2
      workflow.deactivated_by = 3
      workflow.save!
      handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      new_wf = handler.scoper.new
      user = Account.current.users.last

      model_hash = {}
      handler.resolve_activation_deactivation_meta(model_hash, workflow)

      model_hash = { status: 1, activated_by: user.api_name, activated_at: Time.zone.now - 1.day, deactivated_by: user.api_name,
                     deactivated_at: Time.zone.now }
      handler.resolve_activation_deactivation_meta(model_hash, workflow)
      expect(model_hash[:activated_at].to_date == Time.zone.now.to_date).to eq true
      expect(model_hash[:deactivated_at] == workflow.deactivated_at).to eq true
      expect(model_hash[:activated_by]).to eq(user.id)

      model_hash = { status: 1, activated_by: nil, activated_at: nil, deactivated_by: user.api_name,
                     deactivated_at: Time.zone.now }
      handler.resolve_activation_deactivation_meta(model_hash, workflow)
      expect(model_hash[:activated_by]).to eq(nil)
      model_hash = { status: 2, activated_by: nil, activated_at: nil, deactivated_by: nil,
                     deactivated_at: Time.zone.now }
      expect(model_hash[:deactivated_by]).to eq(nil)

      model_hash = { status: 1, activated_by: 2, activated_at: Time.zone.now - 1.day, deactivated_by: 2,
                     deactivated_at: Time.zone.now }
      handler.resolve_activation_deactivation_meta(model_hash, new_wf)
      expect(model_hash[:activated_at].to_date == Time.zone.now.to_date).to eq true
      expect(model_hash[:deactivated_at]).to be_nil

      model_hash = { status: 2, activated_by: 2, activated_at: Time.zone.now - 1.day, deactivated_by: 2,
                     deactivated_at: Time.zone.now - 1.day }
      handler.resolve_activation_deactivation_meta(model_hash, workflow)
      expect(model_hash[:deactivated_at].to_date == Time.zone.now.to_date).to eq true
      expect(model_hash[:activated_at] == workflow.activated_at).to eq true

      model_hash = { status: 2, activated_by: 2, activated_at: Time.zone.now - 1.day, deactivated_by: 2,
                     deactivated_at: Time.zone.now - 1.day }
      handler.resolve_activation_deactivation_meta(model_hash, new_wf)
      expect(model_hash[:deactivated_at].to_date == Time.zone.now.to_date).to eq true
      expect(model_hash[:activated_at]).to be_nil

      model_hash = { status: 2, activated_by: 2, activated_at: Time.zone.now - 1.day, deactivated_by: nil,
                     deactivated_at: Time.zone.now - 1.day }
      handler.resolve_activation_deactivation_meta(model_hash, new_wf)

      model_hash = { status: 3, activated_by: 2, activated_at: Time.zone.now - 10.days, deactivated_by: 2,
                     deactivated_at: Time.zone.now - 10.days }
      handler.resolve_activation_deactivation_meta(model_hash, workflow)
      expect(model_hash[:deactivated_at] == workflow.deactivated_at).to eq true
      expect(model_hash[:activated_at] == workflow.activated_at).to eq true

      model_hash = { status: 3, activated_by: 2, activated_at: Time.zone.now - 10.days, deactivated_by: 2,
                     deactivated_at: Time.zone.now - 10.days }
      workflow.status = 1
      workflow.save!(validate: false)
      handler.resolve_activation_deactivation_meta(model_hash, workflow)
      expect(model_hash[:deactivated_at] == workflow.deactivated_at).to eq true
      expect(model_hash[:activated_at] == workflow.activated_at).to eq true

      model_hash = { status: 3, activated_by: 2, activated_at: Time.zone.now - 10.days, deactivated_by: 2,
                     deactivated_at: Time.zone.now - 10.days }
      handler.resolve_activation_deactivation_meta(model_hash, new_wf)
      expect(model_hash[:activated_at]).to be_nil
      expect(model_hash[:deactivated_at]).to be_nil
      expect(model_hash[:activated_by]).to be_nil
      expect(model_hash[:deactivated_by]).to be_nil
    ensure
      workflow.destroy
    end

    it 'Should handle export and import for activation deactivation case' do
      workflow = create_workflow(Workflow::STATES[:draft], 1)
      workflow.name = SecureRandom.hex
      workflow.save!
      workflow2 = workflow.dup
      workflow2.name = SecureRandom.hex
      workflow2.status = 1
      workflow2.save!

      inactive_wf = workflow.dup
      inactive_wf.name = SecureRandom.hex
      inactive_wf.status = 2
      inactive_wf.api_name = inactive_wf.name
      inactive_wf.save!

      activated_at = Time.zone.now - 1.day
      deactivated_at = Time.zone.now
      user = Account.current.users.last
      workflow.activated_at = activated_at
      workflow.deactivated_at = deactivated_at
      workflow.activated_by = user.id
      workflow.deactivated_by = user.id
      workflow.save!

      handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      model_hash = handler.export(workflow.reload)
      model_hash2 = handler.export(workflow2.reload)
      model_hash2[:activated_by] = nil
      model_hash2[:activated_at] = nil

      expect(model_hash[:activated_by]).to eq(user.api_name)
      expect(model_hash2[:activated_by]).to be_nil

      response = handler.import_old(workflow2, workflow2.reload.api_name, model_hash2)
      expect(response.first).to eq(InstanceManagement::ConfigSetItem.statuses['completed'])
    ensure
      workflow.destroy
      workflow2.destroy
    end
  end

  it 'Should transform and resolve default_category and nested_field in event node' do
    dependent_tkt_field = create_dependent_custom_field(%w[category_1 sub_category_1 item_category_1])
    Workspace.current.clear_ticket_fields_from_cache
    event = [
      { name: 'category', from: 'test', rule_type: %w[nested_rule nested_rule],
        from_nested_rules: [{ name: 'sub_category', value: '' }, { name: 'item_category', value: '' }], to: 'Hardware', to_nested_rules: [{ name: 'sub_category', value: '--' }, { name: 'item_category', value: '--' }], field_type: 'default_category', nested_rule: [{ name: 'sub_category', from: '', to: '--' }, { name: 'item_category', from: '', to: '--' }] }, { name: dependent_tkt_field.prefered_col_name, field_type: 'nested_field', from: 'category 1', rule_type: %w[nested_rule nested_rule], from_nested_rules: [{ name: dependent_tkt_field.nested_fields.first.prefered_col_name, value: 'subcategory 1' }, { name: dependent_tkt_field.nested_fields.last.prefered_col_name, value: 'item 1' }], to: 'category 1', to_nested_rules: [{ name: dependent_tkt_field.nested_fields.first.prefered_col_name, value: 'subcategory 3' }, { name: dependent_tkt_field.nested_fields.last.prefered_col_name, value: '' }], nested_rule: [{ name: dependent_tkt_field.nested_fields.first.prefered_col_name, from: 'subcategory 1', to: 'subcategory 3' }, { name: dependent_tkt_field.nested_fields.last.prefered_col_name, from: 'item 1', to: '' }] }
    ]
    tranform_obj = TicketEventWorkflowTransformer.new
    node_data = tranform_obj.transform_event_data(event, false)
    expect(node_data.first[:from_nested_rules].first[:name]).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('sub_category'))
    expect(node_data.last[:from_nested_rules].first[:name]).to eq(dependent_tkt_field.nested_fields.first.api_name)
    expect(tranform_obj.dependency_hash[:dependencies].uniq.map do |item|
             item[:api_name]
           end.sort).to eq(['category', dependent_tkt_field.api_name])

    resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    res = resolve_obj.resolve_default_category_name('test')
    expect(res).to eq('test')
    node_data = resolve_obj.resolve_event_data(event, false)
    expect(node_data.first[:from_nested_rules].first[:name]).to eq('sub_category')
    expect(node_data.last[:from_nested_rules].first[:name]).to eq(dependent_tkt_field.nested_fields.first.prefered_col_name)
  end

  it 'Should transform and resolve nested fields event and action nodes' do
    dependent_tkt_field = create_dependent_custom_field(%w[category_1 sub_category_1 item_category_1])
    Workspace.current.clear_ticket_fields_from_cache

    # action node
    node_data = [
      {
        'name': dependent_tkt_field.name,
        'field_type': 'nested_field',
        'value': 'Australia',
        'multilevel_key': '',
        'rule_type': 'nested_rule',
        'nested_rules': [
          {
            'name': dependent_tkt_field.nested_fields.first.name,
            'value': 'New South Wales'
          },
          {
            'name': dependent_tkt_field.nested_fields.last.name,
            'value': 'Sydney'
          }
        ],
        'category_name': dependent_tkt_field.name
      }
    ]
    tranform_obj = TicketEventWorkflowTransformer.new
    tranform_obj.transform_node_data(node_data)
    expect(node_data.first[:name]).to eql(dependent_tkt_field.api_name)
    expect(node_data.first[:nested_rules].first[:name]).to eql(dependent_tkt_field.nested_fields.first.api_name)
    expect(node_data.first[:nested_rules].last[:name]).to eql(dependent_tkt_field.nested_fields.last.api_name)

    resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    resolve_obj.resolve_node_data(node_data)
    expect(node_data.first[:name]).to eql(dependent_tkt_field.name)
    expect(node_data.first[:nested_rules].first[:name]).to eql(dependent_tkt_field.nested_fields.first.name)
    expect(node_data.first[:nested_rules].last[:name]).to eql(dependent_tkt_field.nested_fields.last.name)

    # event node
    event_data = [
      {
        'name': dependent_tkt_field.prefered_col_name,
        'field_type': 'nested_field',
        'from': '--',
        'rule_type': %w[
          nested_rule
          nested_rule
        ],
        'from_nested_rules': [
          {
            'name': dependent_tkt_field.nested_fields.first.prefered_col_name,
            'value': '--'
          },
          {
            'name': dependent_tkt_field.nested_fields.last.prefered_col_name,
            'value': '--'
          }
        ],
        'to': '--',
        'to_nested_rules': [
          {
            'name': dependent_tkt_field.nested_fields.first.prefered_col_name,
            'value': '--'
          },
          {
            'name': dependent_tkt_field.nested_fields.last.prefered_col_name,
            'value': '--'
          }
        ],
        'nested_rule': [
          {
            'name': dependent_tkt_field.nested_fields.first.prefered_col_name,
            'from': '--',
            'to': '--'
          },
          {
            'name': dependent_tkt_field.nested_fields.last.prefered_col_name,
            'from': '--',
            'to': '--'
          }
        ]
      }
    ]
    event_data = tranform_obj.transform_event_data(event_data, false)
    expect(event_data.first[:name]).to eql(dependent_tkt_field.api_name)
    expect(event_data.first[:nested_rule].first[:name]).to eql(dependent_tkt_field.nested_fields.first.api_name)
    expect(event_data.first[:nested_rule].last[:name]).to eql(dependent_tkt_field.nested_fields.last.api_name)

    resolve_obj.resolve_event_data(event_data, false)
    expect(event_data.first[:name]).to eql(dependent_tkt_field.prefered_col_name)
    expect(event_data.first[:nested_rule].first[:name]).to eql(dependent_tkt_field.nested_fields.first.prefered_col_name)
    expect(event_data.first[:nested_rule].last[:name]).to eql(dependent_tkt_field.nested_fields.last.prefered_col_name)
  end

  it 'Should transform credentials in webrequest and trigger webhook' do
    options = { name: Faker::Lorem.words(number: 10).join(' '),
                credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: { 'credentials' => { 'username' => Faker::Internet.email, 'password' => SecureRandom.hex(6) } } }
    cred1 = create_test_credentials(options)
    config_obj = InstanceManagement::Core::Configuration.new
    config_obj.source_account_id = Account.current.id

    # webrequest
    data = { additional_config: { type: 3 },
             data: { request_type: 1, url: 'test123', credential_id: cred1.id, title: 'w1', credential_display_name: cred1.name, authentication: {}, headers: {}, test_params: {}, label_id: '1' }, label: 'w1', wf_node: 55_001 }
    cred1.destroy
    obj = TicketEventWorkflowTransformer.new
    res = obj.transform_credential_id(data)
    expect(config_obj.safe_send(:skip_resolve?, Workspace.current, :ItilCredentialConfiguration,
                                res[:data][:credential_id])).to be true

    # trigger webhook tranform
    cred2 = create_test_credentials(options)
    data = { name: 'trigger_webhook', request_type: '1', url: 'etes', credential_id: cred2.id,
             credential_display_name: cred2.name, auth_type: '1', need_authentication: 'true', username: '', password: '', api_key: '' }
    cred2.destroy
    res = obj.transform_trigger_webhook(data)
    expect(config_obj.safe_send(:skip_resolve?, Workspace.current, :ItilCredentialConfiguration,
                                res[:credential_id])).to be true

    # trigger webhook resolve
    obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    obj.resolve_trigger_webhook(data)
  end

  it 'should transform and resolve status' do
    status = Account.current.ticket_statuses.first
    res = TicketEventWorkflowTransformer.new.transform_status_value(status.status_id)
    expect(res).to eq(status.api_name)
  end

  it 'Should trasform with valid and deleted biz calendars' do
    config_obj = InstanceManagement::Core::Configuration.new
    config_obj.source_account_id = Account.current.id
    bh = create_business_calendar
    obj = TicketEventWorkflowTransformer.new
    br_res = obj.transform_created_at({ business_hours_id: bh.id })
    create_business_calendar.destroy
    expect(br_res).to eq({ bh_api_name: bh.api_name , ws_api_name: bh.workspace.api_name })
    bh_id = bh.id
    bh.destroy
    br_res2 = obj.transform_created_at({ business_hours_id: bh_id })
    expect(config_obj.safe_send(:skip_resolve?, Workspace.current, :BusinessCalendarConfiguration, bh_id)).to be true
    expect(br_res2).to eq({ bh_api_name: bh.id , ws_api_name: nil })
  end

  it 'should resolve with valid calendars' do
    bh = create_business_calendar
    br_res = described_class.new.resolve_created_at({ business_hours_id: { bh_api_name: bh.api_name , ws_api_name: bh.workspace.api_name }})
    expect(br_res).to eq(bh.id)
  end

  it 'should resolve business calendar for timer node' do
    bh = create_business_calendar
    res = described_class.new.resolve_business_hours_id({ data: { based_on: {'type_id' => { bh_api_name: bh.api_name , ws_api_name: bh.workspace.api_name }}}})
    expect(res[:data][:based_on]['type_id']).to eq(bh.id.to_s)
    bh.destroy
    res = described_class.new.resolve_business_hours_id({ data: { based_on: {'type_id' => { bh_api_name: bh.api_name , ws_api_name: bh.workspace.api_name }}}})
    expect(res[:data][:based_on]['type_id']).to be_nil
    res = described_class.new.resolve_business_hours_id({ data: { based_on: {}}})
    expect(res[:data][:based_on]).to eq({})
  end

  it 'should transform biz calendars for timer node' do
    config_obj = InstanceManagement::Core::Configuration.new
    config_obj.source_account_id = Account.current.id
    bh = create_business_calendar
    bh_id = bh.id
    n_data = {
      data: {
        based_on: {
          value: 2,
          type: 2,
          type_id: bh_id
        }
      }
    }
    obj = TicketEventWorkflowTransformer.new
    res = obj.transform_business_hours_id(n_data.dup)
    expect(res).to eq({ data: {based_on: { 'value' => 2, 'type' => 2, 'type_id' => { bh_api_name: bh.api_name , ws_api_name: bh.workspace.api_name }}}})
    bh_new = create_business_calendar
    bh_id = bh_new.id
    bh_new.destroy
    n_data[:data][:based_on][:type_id] = bh_id
    obj.transform_business_hours_id(n_data)
    expect(config_obj.safe_send(:skip_resolve?, Workspace.current, :BusinessCalendarConfiguration, bh_id)).to be true
  end

  it 'Should transform send_email_to order and new format' do
    old_format = {
      name: 'send_email_to',
      email_from: '3',
      email_to: '-9',
      email_subject: '',
      email_body: '',
      value: [
        '-9'
      ]
    }
    handler = TicketEventWorkflowTransformer.new
    handler.transform_send_email_to(old_format)
    expected_response = { name: 'send_email_to', email_from: '3', email_subject: '', email_body: '', value: ['-9'],
                          email_to: { 'ag_list' => [], 'user' => ['-9'], 'rg_list' => [], 'lookup_data' => [] } }
    expect(old_format).to eq(expected_response)

    new_format = {
      name: 'send_email_to',
      email_from: '3',
      email_to: {
        user: [
          '-3'
        ],
        rg_list: [],
        sr_lookup_fields: {},
        external_emails: [],
        lookup_data: []
      },
      email_subject: '',
      email_body: '',
      init_data: {
        user_info: [],
        rg_list_info: []
      }
    }
    handler.transform_send_email_to(new_format)
    expected_response = { name: 'send_email_to', email_from: '3',
                          email_to: { :user => ['-3'], :rg_list => [], :sr_lookup_fields => {}, :external_emails => [], :lookup_data => [], 'user' => nil, 'rg_list' => [], 'ag_list' => [], 'lookup_data' => [] }, email_subject: '', email_body: '', init_data: { user_info: [], rg_list_info: [] } }
    expect(new_format).to eq(expected_response)
  end

  it 'should resolve remove bo_api_name key for reader node' do
    department1 = create_department
    department2 = create_department
    model_hash = {
      label: 'test field is test', wf_node: 60_001,
      data: {
        "any": [
          {
            "evaluate_on": 'ticket',
            "name": 'department_name',
            "parent_value": '',
            "multilevel_key": 'Ticket Fields',
            "multilevel_label": 'Ticket Fields.Department Name',
            "operator": 'is',
            "value": 'test'
          },
          {
            "evaluate_on": 'ticket',
            "name": 'department_name',
            "parent_value": '',
            "multilevel_key": 'Ticket Fields',
            "multilevel_label": 'Ticket Fields.Department Name',
            "operator": 'includes',
            "value": [
              department1.api_name,
              department2.api_name
            ]
          }
        ]
      }
    }
    handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    res = handler.resolve_condition_node(model_hash)
    expect(res[:data][:any].last[:value]).to eql([department1.name, department2.name])
    # Resolve must yield an integer that never matches an existing department id;
    # rand(1123) flaked when find_by(id: id) existed (returns .name → non-nil).
    allow(handler).to receive(:resolve).and_return(Account.current.departments.maximum(:id).to_i + 1_000_000)
    res = handler.resolve_value_from_api_name('model_hash', :department_name, nil)
    expect(res).to be_nil
  end

  it 'should exclude child workflows' do
    wf_obj = Object.new.extend(WorkflowsHelper)
    params = { account_id: Account.current.id, module_id: 1 }
    ActsAsTenant.current_tenant = Account.current
    wf1 = wf_obj.create_workflow(params)
    wf2 = wf_obj.create_workflow(params)
    params[:parent_id] = wf1.id
    child_wf = wf_obj.create_workflow(params)
    child_wf.status = 3
    child_wf.save!(validate: false)
    obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    expect(obj.scoper.map(&:id).sort).to eq([wf1.id, wf2.id])
  ensure
    wf1.destroy
    wf2.destroy
    child_wf.destroy
  end

  it "should resolve status value" do
    module_handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    status = Account.current.ticket_statuses.new({ is_default: true, name: 'open1', status_id: 10})
    status.safe_send(:set_api_name)
    status.save(validate: false)
    expect(module_handler.send(:resolve_status_value, status.api_name)).to eq(status.status_id)
    expect(module_handler.send(:resolve_status_value, "test")).to eq("test")
  ensure
    status&.delete
  end

  it "should resolve source value" do
    module_handler = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    knowledge_cue_source = double('Helpdesk::TicketSource', choice_id: 17, api_name: 'knowledge_cues'  )
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:ticket_sources_from_cache).and_return([knowledge_cue_source])
    expect(module_handler.send(:resolve_source_value, knowledge_cue_source.api_name)).to eq(knowledge_cue_source.choice_id)
    expect(module_handler.send(:resolve_source_value, "test")).to eq("test")
  end

  it 'should transform and resolve default and custom fields' do
    tranform_obj = TicketEventWorkflowTransformer.new
    resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    # source
    source = Account.current.ticket_sources.first
    expect(tranform_obj.transform_value_to_api_name(source.choice_id, :source, nil)).to eq(source.api_name)
    expect(resolve_obj.resolve_value_from_api_name(source.api_name, :source, nil)).to eq(source.choice_id)

    # department
    dept = create_department
    expect(tranform_obj.transform_value_to_api_name(dept.name, :department_name, nil)).to eq(dept.api_name)
    expect(resolve_obj.resolve_value_from_api_name(dept.api_name, :department_name, nil)).to eq(dept.name)
    expect(tranform_obj.transform_value_to_api_name(dept.id, :department_id_value, nil)).to eq(dept.api_name)
    expect(resolve_obj.resolve_value_from_api_name(dept.api_name, :department_id_value, nil)).to eq(dept.id)
    allow(Va::Constants::WF_LOOKUP_MAPPER_BY_NAME).to receive(:key?).and_return(true)
    allow(Va::Constants::WF_LOOKUP_MAPPER_BY_NAME).to receive(:[]).and_return('Itil::Department')
    expect(tranform_obj.transform_value_to_api_name(dept.id, :test, nil)).to eq(dept.api_name)

    # catalog items
    category = create_service_category(nil, workspace_id: Workspace.primary_workspace_display_id)
    service_item = create_service_item(category.id)
    expect(tranform_obj.transform_value_to_api_name(service_item.id, :generate_document, false)).to eq(service_item.api_name)

    # custom lookup field - tranform
    field = create_lookup_field(Workspace.current.display_id, 5)
    user = Account.current.users.order(:id).first
    data = [{ name: field.prefered_col_name, value: user.id, field_type: field.field_type }]
    tranform_obj.evaluate_on = 'ticket'
    tranform_obj.transform_node_data(data)
    expect(data.first[:name]).to eq(field.api_name)
    expect(data.first[:value]).to eq(user.api_name)

    # custom lookup field - resolve
    resolve_obj.evaluate_on = 'ticket'
    resolve_obj.resolve_node_data(data)
    expect(data.first[:name]).to eq(field.prefered_col_name)
    expect(data.first[:value].to_i).to eq(user.id)
    data = [{ name: field.prefered_col_name, value: user.id, field_type: field.field_type }]
    allow(resolve_obj).to receive(:resolve_field_name).and_return(nil)
    tranform_obj.evaluate_on = 'ticket'
    tranform_obj.transform_node_data(data)
    resolve_obj.resolve_node_data(data)
    expect(data.first[:name]).to eq(nil)
  ensure
    dept.destroy
  end

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return internal url for dynamic model' do
      workflow = create_workflow(Workflow::STATES[:active], 1)
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: workflow.api_name, module_type: 'TicketEventWorkflowConfiguration')
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{workflow.workspace_id}/admin/ticket_automators/#{workflow.id}")
    ensure
      workflow.destroy
    end
  end

  it 'should transform task fields in add_task_action' do
    module_handler = TicketEventWorkflowTransformer.new
    results_arr = []
    node_hash = Account.current.ticket_task_form.fields.each_with_object({}) do|field, hash|
      next unless field.custom?
      hash[field.name] = Faker::Name.name
      hash[field.name] = '100' if field.type == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
      results_arr << field.api_name.to_sym
    end.with_indifferent_access
    node_hash['test_note'] = '1'
    expect(module_handler.safe_send(:transform_task_custom_fields, node_hash).keys).to be_eql(results_arr)
  end

  describe '#clean_filter_and_return' do
    let(:handler) { InstanceManagement::Modules::TicketEventWorkflowConfiguration.new }
    let(:filter_with_resolver_meta) { { key1: 'value1', resolver_meta: 'some_meta' } }
    let(:filter_without_resolver_meta) { { key1: 'value1' } }

    it 'removes :resolver_meta key if present' do
      result = handler.send(:clean_filter_and_return, filter_with_resolver_meta)
      expect(result).to eq({ key1: 'value1' })
      expect(result).not_to have_key(:resolver_meta)
    end

    it 'returns filter unchanged if :resolver_meta key is not present' do
      result = handler.send(:clean_filter_and_return, filter_without_resolver_meta)
      expect(result).to eq(filter_without_resolver_meta)
    end
  end

  describe '#resolve_reader_sr_placeholder' do
    let(:handler) { InstanceManagement::Modules::TicketEventWorkflowConfiguration.new }
    let(:filter) { { item_id: 'some_item_id', value: 'some_field_api_name', resolver_meta: 'meta_value' } }
    let(:resolved_item_id) { '123' }
    let(:item) { double('CatalogItem', id: 123) }
    let(:item_field) { double('Field', api_name: 'some_field_api_name', name: 'Some Field', id: 456) }

    context 'when resolved_item_id is present and item and item_field are found' do
      before do
        allow(handler).to receive(:resolve).with(:CatalogItemConfiguration, 'some_item_id').and_return(resolved_item_id)
        allow(Account.current.catalog_items).to receive(:find_by).with(id: resolved_item_id).and_return(item)
        allow(item).to receive(:flat_fields).and_return([item_field])
        allow(handler).to receive(:sr_field_by_api_name).with([item_field], 'some_field_api_name').and_return(item_field)
        allow(::Itil::BusinessObject::ImLegoFieldsHelper).to receive(:resolve_nested_fields).and_return(filter)
      end

      it 'resolves the filter correctly' do
        result = handler.resolve_reader_sr_placeholder(filter)
        expect(result[:item_id]).to eq('123')
        expect(result[:value]).to eq('Some Field')
        expect(result[:field_id]).to eq(456)
        expect(result).not_to have_key(:resolver_meta)
      end
    end

    context 'when resolved_item_id is nil' do
      before do
        allow(handler).to receive(:resolve).with(:CatalogItemConfiguration, 'some_item_id').and_return(nil)
        allow(Account.current.catalog_items).to receive(:find_by).with(id: 'some_item_id').and_return(nil)
      end

      it 'returns cleaned filter when resolved_item_id is nil' do
        result = handler.resolve_reader_sr_placeholder(filter)
        expect(result).to eq(filter.except(:resolver_meta))
        expect(result).not_to have_key(:resolver_meta)
      end
    end

    context 'when item is blank' do
      before do
        allow(handler).to receive(:resolve).with(:CatalogItemConfiguration, 'some_item_id').and_return('123')
        allow(Account.current.catalog_items).to receive(:find_by).with(id: '123').and_return(nil)
      end

      it 'returns cleaned filter when item is blank' do
        result = handler.resolve_reader_sr_placeholder(filter)
        expect(result).to eq(filter.except(:resolver_meta))
        expect(result).not_to have_key(:resolver_meta)
      end
    end

    context 'when item_field is blank' do
      before do
        allow(handler).to receive(:resolve).with(:CatalogItemConfiguration, 'some_item_id').and_return('123')
        allow(Account.current.catalog_items).to receive(:find_by).with(id: '123').and_return(item)
        allow(item).to receive(:flat_fields).and_return([])
        allow(handler).to receive(:sr_field_by_api_name).with([], 'some_field_api_name').and_return(nil)
      end

      it 'returns cleaned filter when item_field is blank' do
        result = handler.resolve_reader_sr_placeholder(filter)
        expect(result).to eq(filter.except(:resolver_meta))
        expect(result).not_to have_key(:resolver_meta)
      end
    end
  end

  it 'should transform/mark catalog items in requested items subconditions of condition nodes' do
    test_instance = TicketEventWorkflowTransformer.new
    h = {name: Faker::Lorem.characters(number: 20), value: Faker::Lorem.characters(number: 20)}
    res = test_instance.safe_send(:transform_requested_catalog_items, h)
    expect(h).to be_eql(res)

    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    fn = "cf_#{l}_#{@account.id}"
    l2 = "#{l}_2"
    fn2 = "cf_#{l2}_#{@account.id}"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn, operator: 'is', value: 'hello', field_type: 'custom_text'},
          {name: fn2, operator: 'is_not', value: 'due_by', rhs_field_type: 'date_time', rhs_parent_value: 'alert',
            rhs_multilevel_key: 'Primary Alert Fields', rhs_multilevel_label: 'Primary Alert Fields.Due date', field_type: 'custom_date'}]}}
    item_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    marked_item_id = InstanceManagement::Utils.apply_not_transformed_mark(ci1.id)

    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(entity_api_name: l, name: fn), OpenStruct.new(entity_api_name: l2, name: fn2)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    a = sd1.dig(:subconditions, item_ws_api_name)&.detect { |h| h[:name] == l }
    b = sd1.dig(:subconditions, item_ws_api_name)&.detect { |h| h[:name] == l2 }
    expect(a).to be_truthy
    expect(b).to be_truthy

    Account.any_instance.unstub(:catalog_items)
    assoc.unstub(:find_by)
    ci1.unstub(:flat_fields)
    test_instance.cat_items_lfu.flush

    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(nil)

    sd2 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd2)
    a = sd2.dig(:subconditions, marked_item_id)&.detect { |h| h[:name] == fn }
    b = sd2.dig(:subconditions, marked_item_id)&.detect { |h| h[:name] == fn2 }
    expect(a).to be_truthy
    expect(b).to be_truthy
  end

  it 'should resolve catalog items in requested items subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    h = {name: Faker::Lorem.characters(number: 20), value: Faker::Lorem.characters(number: 20)}
    res = test_instance.safe_send(:resolve_requested_catalog_items, h)
    expect(h).to be_eql(res)

    l = Faker::Lorem.characters(number: 10)
    fn = "cf_#{l}_#{@account.id}"
    item_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    subcon_data = {subconditions:
      {item_ws_api_name =>
        [{name: l, operator: 'is', value: 'foo', field_type: 'custom_text'}]}}

    assoc = @account.catalog_items.none
    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: fn, entity_api_name: l)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(fn)

    Workspace.any_instance.unstub(:catalog_items)
    InstanceManagement::Utils.unstub(:ws_by_api_name)
    assoc.unstub(:find_by)
    ci1.unstub(:flat_fields)
    test_instance.context_cat_items_lfu(ci1.workspace.entity_api_name).flush

    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(nil)

    sd2 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd2)
    expect(sd2.dig(:subconditions, item_ws_api_name, 0, :name)).to be_eql(l)
  end

  it 'should transform/mark nested fields in subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    nf1, nf1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    nf2, nf2n = "cf_#{l}_2_#{@account.id}", "#{l}_2"
    nf3, nf3n = "cf_#{l}_3_#{@account.id}", "#{l}_3"

    v = Faker::Lorem.characters(number: 10)
    v1, v1n = "#{v}_1", "#{l}::#{v}_1"
    v2, v2n = "#{v}_2", "#{l}::#{v}_2"
    v3, v3n = "#{v}_3", "#{l}::#{v}_3"

    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: nf1, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule',
           nested_rules:
            [{name: nf2, value: v2},
             {name: nf3, value: v3}]}]}}
    item_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)

    test_instance = TicketEventWorkflowTransformer.new
    assoc = @account.catalog_items.none
    f2 = OpenStruct.new(name: nf2, entity_api_name: nf2n)
    f3 = OpenStruct.new(name: nf3, entity_api_name: nf3n)
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: nf1, entity_api_name: nf1n, nested_fields: [f2, f3])])
    allow(test_instance).to receive(:transform_catalog_field_value).and_return(v1n, v2n, v3n)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name, 0, :name)).to be_eql(nf1n)
    expect(sd1.dig(:subconditions, item_ws_api_name, 0, :value)).to be_eql(v1n)
    a = sd1.dig(:subconditions, item_ws_api_name, 0, :nested_rules)&.detect { |h| h[:name] == nf2n }
    b = sd1.dig(:subconditions, item_ws_api_name, 0, :nested_rules)&.detect { |h| h[:value] == v2n }
    expect(a).to be_truthy
    expect(b).to be_truthy

    test_instance.cat_items_lfu.flush

    sf = Faker::Lorem.characters(number: 20)
    sd3 = {subconditions:
      {ci1.id.to_s =>
        [{name: sf, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule',
           nested_rules:
            [{name: nf2, value: v2},
             {name: nf3, value: v3}]}]}}

    test_instance.safe_send(:transform_requested_catalog_items, sd3)
    expect(sd3.dig(:subconditions, item_ws_api_name, 0, :name)).to be_eql(InstanceManagement::Utils.apply_not_transformed_mark(sf))

    ci1.unstub(:flat_fields)
    test_instance.unstub(:transform_catalog_field_value)
    test_instance.cat_items_lfu.flush

    marked_nf2 = InstanceManagement::Utils.apply_not_transformed_mark(nf2)
    marked_nf3 = InstanceManagement::Utils.apply_not_transformed_mark(nf3)
    f2 = OpenStruct.new(name: Faker::Lorem.characters(number: 10), entity_api_name: nf2n)
    f3 = OpenStruct.new(name: Faker::Lorem.characters(number: 10), entity_api_name: nf3n)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: nf1, entity_api_name: nf1n, nested_fields: [f2, f3])])
    allow(test_instance).to receive(:transform_catalog_field_value).and_return(v1n)

    sd2 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd2)
    expect(sd2.dig(:subconditions, item_ws_api_name, 0, :name)).to be_eql(nf1n)
    expect(sd2.dig(:subconditions, item_ws_api_name, 0, :value)).to be_eql(v1n)
    a = sd2.dig(:subconditions, item_ws_api_name, 0, :nested_rules)&.detect { |h| h[:name] == marked_nf2 }
    b = sd2.dig(:subconditions, item_ws_api_name, 0, :nested_rules)&.detect { |h| h[:name] == marked_nf3 }
    expect(a).to be_truthy
    expect(b).to be_truthy
  end

  it 'should resolve nested fields in subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    nf1, nf1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    nf2, nf2n = "cf_#{l}_2_#{@account.id}", "#{l}_2"
    nf3, nf3n = "cf_#{l}_3_#{@account.id}", "#{l}_3"

    v = Faker::Lorem.characters(number: 10)
    v1, v1n = "#{v}_1", "#{l}::#{v}_1"
    v2, v2n = "#{v}_2", "#{l}::#{v}_2"
    v3, v3n = "#{v}_3", "#{l}::#{v}_3"

    item_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    subcon_data = {subconditions:
      {item_ws_api_name =>
        [{name: nf1n, operator: 'is', field_type: 'nested_field', value: v1n, rule_type: 'nested_rule',
           nested_rules:
            [{name: nf2n, value: v2n},
             {name: nf3n, value: v3n}]}]}}

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    assoc = @account.catalog_items.none
    f2 = OpenStruct.new(name: nf2, entity_api_name: nf2n)
    f3 = OpenStruct.new(name: nf3, entity_api_name: nf3n)
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: nf1, entity_api_name: nf1n, nested_fields: [f2, f3])])
    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)
    allow(test_instance).to receive(:resolve_catalog_field_value).and_return(v1, v2, v3)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(nf1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(v1)
    a = sd1.dig(:subconditions, ci1.id.to_s, 0, :nested_rules)&.detect { |h| h[:name] == nf2 }
    b = sd1.dig(:subconditions, ci1.id.to_s, 0, :nested_rules)&.detect { |h| h[:value] == v2 }
    expect(a).to be_truthy
    expect(b).to be_truthy
  end

  it 'should transform/mark service request RHS fields in subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ci2 = @account.catalog_items.reorder('id DESC').limit(1).offset(1).first
    l = Faker::Lorem.characters(number: 10)
    fn1, fn1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    fn2, fn2n = "cf_#{l}_2_#{@account.id}", "#{l}_2"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'is', value: fn2,
          sr_fields: {ci2.id.to_s => {'name' => Faker::Lorem.characters(number: 20), 'value' => fn2}},
          rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: ci2.id.to_s, field_type: 'custom_date'}]}}
    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    item_ws_api_name2 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci2.entity_api_name, ci2.workspace.entity_api_name)

    test_instance = TicketEventWorkflowTransformer.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1, ci2)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: fn1, entity_api_name: fn1n)])
    allow(ci2).to receive(:flat_fields).and_return([OpenStruct.new(name: fn2, entity_api_name: fn2n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql(fn2n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :rhs_item_id)).to be_eql(item_ws_api_name2)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :sr_fields, item_ws_api_name2, 'value')).to be_eql(fn2n)
  end

  it 'should resolve service request RHS fields in subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ci2 = @account.catalog_items.reorder('id DESC').limit(1).offset(1).first
    l = Faker::Lorem.characters(number: 10)
    nf1, nf1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    nf2, nf2n = "cf_#{l}_2_#{@account.id}", "#{l}_2"

    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    item_ws_api_name2 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci2.entity_api_name, ci2.workspace.entity_api_name)
    subcon_data = {subconditions:
      {item_ws_api_name1 =>
        [{name: nf1n, operator: 'is', value: nf2n,
          sr_fields: {ci2.id.to_s => {'name' => Faker::Lorem.characters(number: 20), 'value' => nf2n}},
          rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date'}]}}

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1, ci2)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: nf1, entity_api_name: nf1n)])
    allow(ci2).to receive(:flat_fields).and_return([OpenStruct.new(name: nf2, entity_api_name: nf2n)])
    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(nf1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(nf2)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :rhs_item_id)).to be_eql(ci2.id.to_s)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :sr_fields, ci2.id.to_s, 'value')).to be_eql(nf2)
  end

  it 'should transform/mark dropdown and lookup fields in subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    v = Faker::Lorem.characters(number: 10)
    fn1, fn1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    v1, v1n = "#{v}_1", "#{l}::#{v}_1"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'is', value: v1, field_type: 'custom_dropdown'}]}}
    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)

    test_instance = TicketEventWorkflowTransformer.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: fn1, entity_api_name: fn1n)])
    allow(test_instance).to receive(:transform_catalog_field_value).and_return(v1n)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql(v1n)

    test_instance.unstub(:transform_catalog_field_value)
    test_instance.cat_items_lfu.flush

    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'includes', value: [v1], field_type: 'custom_lookup_bigint',
          getter: 'lookup_field', data_source: 'locations'}]}}

    allow(test_instance).to receive(:transform_value).and_return([v1n])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql([v1n])

    test_instance.unstub(:transform_value)
    test_instance.cat_items_lfu.flush

    og_id = Faker::Number.number(digits: 10)
    bo_api_name = Faker::Lorem.characters(number: 10)
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'includes_any', value: [v1], field_type: 'custom_multi_lookup',
          getter: 'lookup_field', data_source: "bo_#{og_id}"}]}}

    bo_assoc = @account.business_objects.none
    bo = OpenStruct.new(entity_api_name: bo_api_name)
    allow_any_instance_of(Account).to receive(:business_objects).and_return(bo_assoc)
    allow(bo_assoc).to receive(:find_by).and_return(bo)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql([v1])
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :bo_api_name)).to be_eql(bo_api_name)
  end

  it 'should resolve dropdown and lookup fields in subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    v = Faker::Lorem.characters(number: 10)
    f1, f1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    v1, v1n = "#{v}_1", "#{l}::#{v}_1"

    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    subcon_data = {subconditions:
      {item_ws_api_name1 =>
        [{name: f1n, operator: 'is', value: v1n, field_type: 'custom_dropdown'}]}}

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: f1, entity_api_name: f1n)])
    allow(test_instance).to receive(:resolve_catalog_field_value).and_return(v1)
    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(f1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(v1)

    test_instance.unstub(:resolve_catalog_field_value)
    test_instance.context_cat_items_lfu(ci1.workspace.entity_api_name).flush

    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: f1n, operator: 'includes', value: [v1n], field_type: 'custom_lookup_bigint',
          getter: 'lookup_field', data_source: 'locations'}]}}

    allow(test_instance).to receive(:resolve_value).and_return([v1])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(f1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql([v1])

    test_instance.unstub(:resolve_value)
    test_instance.context_cat_items_lfu(ci1.workspace.entity_api_name).flush

    og_id = Faker::Number.number(digits: 10)
    res_id = Faker::Number.number(digits: 10)
    bo_api_name = Faker::Lorem.characters(number: 10)
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: f1n, operator: 'includes_any', value: [v1], field_type: 'custom_multi_lookup',
          getter: 'lookup_field', data_source: "bo_#{og_id}", bo_api_name: bo_api_name}]}}

    bo_assoc = @account.business_objects.none
    bo = OpenStruct.new(entity_api_name: bo_api_name)
    allow_any_instance_of(Account).to receive(:business_objects).and_return(bo_assoc)
    allow(bo_assoc).to receive(:find_by).and_return(bo)
    allow(test_instance).to receive(:resolve).and_return(res_id)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(f1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql([v1])
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :bo_api_name)).to be_nil
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :data_source)).to be_eql("bo_#{res_id}")
  end

  it 'should transform/mark Ticket, User and Task RHS fields in subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    l = Faker::Lorem.characters(number: 10)
    fn1, fn1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    tf1, tf1n = "#{l}_1_#{@account.id}", "#{l}_1"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'is', value: tf1, rhs_field_type: 'date', rhs_parent_value: 'ticket',
          rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'}]}}
    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    ticket_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(tf1n, ws.entity_api_name)

    test_instance = TicketEventWorkflowTransformer.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Workspace).to receive(:all_ticket_fields_from_cache).and_return([OpenStruct.new(name: tf1, entity_api_name: tf1n, workspace: ws)])
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: fn1, entity_api_name: fn1n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql(ticket_ws_api_name)

    Workspace.any_instance.unstub(:all_ticket_fields_from_cache)
    test_instance.cat_items_lfu.flush

    uf1, uf1n = "cf_#{l}_1", "#{l}_1"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'is', value: uf1, rhs_field_type: 'date', rhs_parent_value: 'requester',
          rhs_multilevel_key: 'Requester Fields', rhs_multilevel_label: 'Requester Fields.date', field_type: 'custom_date'}]}}

    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([OpenStruct.new(name: uf1, entity_api_name: uf1n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql(uf1n)

    ContactForm.any_instance.unstub(:contact_fields_from_cache)
    test_instance.cat_items_lfu.flush

    task1, task1n = "cf_#{l}_1", "#{l}_1"
    subcon_data = {subconditions:
      {ci1.id.to_s =>
        [{name: fn1, operator: 'is', value: task1, rhs_field_type: 'date', rhs_parent_value: 'task',
          rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'}]}}

    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([OpenStruct.new(name: task1, entity_api_name: task1n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:transform_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :name)).to be_eql(fn1n)
    expect(sd1.dig(:subconditions, item_ws_api_name1, 0, :value)).to be_eql(task1n)
  end

  it 'should resolve Ticket, User and Task RHS fields in subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    l = Faker::Lorem.characters(number: 10)
    fn1, fn1n = "cf_#{l}_1_#{@account.id}", "#{l}_1"
    tf1, tf1n = "#{l}_1_#{@account.id}", "#{l}_1"

    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    tf_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(tf1n, ci1.workspace.entity_api_name)
    subcon_data = {subconditions:
      {item_ws_api_name1 =>
        [{name: fn1n, operator: 'is', value: tf_ws_api_name1, rhs_field_type: 'date', rhs_parent_value: 'ticket',
          rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'}]}}

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow_any_instance_of(Workspace).to receive(:all_ticket_fields_from_cache).and_return([OpenStruct.new(name: tf1, entity_api_name: tf1n, workspace_id: ws.display_id)])
    allow(assoc).to receive(:find_by).and_return(ci1)
    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: fn1, entity_api_name: fn1n)])
    allow(InstanceManagement::Utils).to receive(:ws_by_api_name).and_return(ws)

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(fn1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(tf1)

    test_instance.context_cat_items_lfu(ci1.workspace.entity_api_name).flush

    uf1, uf1n = "cf_#{l}_1", "#{l}_1"
    subcon_data = {subconditions:
      {item_ws_api_name1 =>
        [{name: fn1n, operator: 'is', value: uf1n, rhs_field_type: 'date', rhs_parent_value: 'requester',
          rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'}]}}

    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([OpenStruct.new(name: uf1, entity_api_name: uf1n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(fn1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(uf1)

    test_instance.context_cat_items_lfu(ci1.workspace.entity_api_name).flush

    taskf1, taskf1n = "cf_#{l}_1", "#{l}_1"
    subcon_data = {subconditions:
      {item_ws_api_name1 =>
        [{name: fn1n, operator: 'is', value: taskf1n, rhs_field_type: 'date', rhs_parent_value: 'task',
          rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'}]}}

    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([OpenStruct.new(name: taskf1, entity_api_name: taskf1n)])

    sd1 = subcon_data.deep_dup
    test_instance.safe_send(:resolve_requested_catalog_items, sd1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :name)).to be_eql(fn1)
    expect(sd1.dig(:subconditions, ci1.id.to_s, 0, :value)).to be_eql(taskf1)
  end

  it 'should mark missing dependencies in requested items subconditions of condition nodes' do
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ci2 = @account.catalog_items.reorder('id DESC').limit(1).offset(1).first
    ci3 = @account.catalog_items.reorder('id DESC').limit(1).offset(2).first
    ci1s, ci2s, ci3s = ci1.id.to_s, ci2.id.to_s, ci3.id.to_s

    l, m, n, p, q = Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)
    r, o, s, t, u = Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)
    rn, on, sn, tn, un = "cf_#{r}_#{@account.id}", "cf_#{o}_#{@account.id}", "cf_#{s}_#{@account.id}", "cf_#{t}_#{@account.id}", "cf_#{u}_#{@account.id}"

    ch1 = Faker::Lorem.characters(number: 10)
    ch1v = Faker::Lorem.characters(number: 10)
    ch1n = "#{tn}::#{ch1v}"
    ch1o = OpenStruct.new(id: ch1, value: ch1v, internal_name: ch1n)

    lv1 = Faker::Number.number(digits: 10)
    lv1n = Faker::Lorem.characters(number: 10)

    sd1 = {subconditions:
      { ci2s =>
          [{name: rn, operator: 'is', value: Faker::Lorem.characters(number: 10), field_type: 'custom_dropdown', marker: :a},

            {name: sn, operator: 'is', value: rn, rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :b,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},
            {name: sn, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :c,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},
            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :h,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},

            {name: sn, operator: 'is', value: rn, rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :d,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},
            {name: sn, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :e,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},
            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :i,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},

            {name: sn, operator: 'is', value: rn, rhs_field_type: 'date', rhs_parent_value: 'task', marker: :f,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'},
            {name: sn, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'task', marker: :g,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'},
            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'task', marker: :j,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'}],
        ci1s =>
          [{name: l, operator: 'is', value: Faker::Lorem.characters(number: 10), field_type: 'custom_dropdown', marker: :s},

            {name: tn, operator: 'is', value: ch1v, marker: :as},
            {name: un, operator: 'is', value: lv1, marker: :bs},
            {name: u, operator: 'is', value: lv1, marker: :cs},

            {name: m, operator: 'includes', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_lookup_bigint', getter: 'lookup_field', data_source: 'locations', marker: :t},
            {name: n, operator: 'includes_any', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_multi_lookup', getter: 'lookup_field', data_source: "bo_#{Faker::Number.number(digits: 5)}", marker: :u},
            {name: on, operator: 'includes_any', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_multi_lookup', getter: 'lookup_field', data_source: "bo_#{Faker::Number.number(digits: 5)}", marker: :v},

            {name: p, operator: 'is', value: Faker::Lorem.characters(number: 10), sr_fields: {ci2s => {'name' => Faker::Lorem.characters(number: 20), 'value' => sn}}, rhs_parent_value: 'service_request_fields',
              rhs_field_type: 'date', rhs_item_id: ci2s, field_type: 'custom_date', marker: :x},
            {name: rn, operator: 'is', value: Faker::Lorem.characters(number: 10), sr_fields: {ci3s => {'name' => Faker::Lorem.characters(number: 20), 'value' => q}}, rhs_parent_value: 'service_request_fields',
              rhs_field_type: 'date', rhs_item_id: ci3s, field_type: 'custom_date', marker: :y},
            {name: rn, operator: 'is', value: sn, sr_fields: {ci3s => {'name' => Faker::Lorem.characters(number: 20), 'value' => q}}, rhs_parent_value: 'service_request_fields',
              rhs_field_type: 'date', rhs_item_id: ci2s, field_type: 'custom_date', marker: :z},
            {name: rn, operator: 'is', value: on, sr_fields: {ci2s => {'name' => Faker::Lorem.characters(number: 20), 'value' => q}}, rhs_parent_value: 'service_request_fields',
              rhs_field_type: 'date', rhs_item_id: ci2s, field_type: 'custom_date', marker: :w}]}}
    item_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    item_ws_api_name2 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci2.entity_api_name, ci2.workspace.entity_api_name)

    test_instance = TicketEventWorkflowTransformer.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by) do |arg|
      case arg[:id]
      when ci1s then ci1
      when ci2s then ci2
      end
    end

    allow(ci1).to receive(:flat_fields).and_return([OpenStruct.new(name: on, entity_api_name: o), OpenStruct.new(name: rn, entity_api_name: r),
      OpenStruct.new(name: tn, entity_api_name: t, choices: [ch1o]), OpenStruct.new(name: un, entity_api_name: u, data_source: 1)])
    allow(ci2).to receive(:flat_fields).and_return([OpenStruct.new(name: sn, entity_api_name: s)])
    allow_any_instance_of(Workspace).to receive(:all_ticket_fields_from_cache).and_return([])
    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([])
    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([])
    allow(test_instance).to receive(:transform_value) do |fv, _|
      case fv
      when lv1 then lv1n
      end
    end
    test_instance.safe_send(:transform_requested_catalog_items, sd1)

    dg1 = sd1.dig(:subconditions, item_ws_api_name) || []
    dg2 = sd1.dig(:subconditions, item_ws_api_name2) || []
    [
      dg2.detect { |h| h[:marker] == :a && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(rn) },

      dg2.detect { |h| h[:marker] == :b && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(rn) },
      dg2.detect { |h| h[:marker] == :c && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(r) },
      dg2.detect { |h| h[:marker] == :d && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(rn) },

      dg2.detect { |h| h[:marker] == :e && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(r) },
      dg2.detect { |h| h[:marker] == :f && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(rn) },
      dg2.detect { |h| h[:marker] == :g && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(r) },

      dg2.detect { |h| h[:marker] == :h && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(s) },
      dg2.detect { |h| h[:marker] == :i && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(s) },
      dg2.detect { |h| h[:marker] == :j && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(s) },

      dg1.detect { |h| h[:marker] == :s && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(l) },

      dg1.detect { |h| h[:marker] == :as && h[:name] == t && h[:value] = ch1n },
      dg1.detect { |h| h[:marker] == :bs && h[:name] == u && h[:value] = lv1n },
      dg1.detect { |h| h[:marker] == :cs && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(u) },

      dg1.detect { |h| h[:marker] == :t && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(m) },
      dg1.detect { |h| h[:marker] == :u && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(n) },
      dg1.detect { |h| h[:marker] == :v && h[:name] == o && !h.key?(:bo_api_name) },

      dg1.detect { |h| h[:marker] == :w && h[:value] == InstanceManagement::Utils.apply_not_transformed_mark(on) },
      dg1.detect { |h| h[:marker] == :x && h[:name] == InstanceManagement::Utils.apply_not_transformed_mark(p) },
      dg1.detect { |h| h[:marker] == :y && h[:name] == r && h[:rhs_item_id] == InstanceManagement::Utils.apply_not_transformed_mark(ci3s) },
      dg1.detect { |h| h[:marker] == :z && h[:sr_fields].key?(InstanceManagement::Utils.apply_not_transformed_mark(ci3s)) },
    ].each do |c|
      expect(c).to be_truthy
    end
  end

  it 'should skip marked/missing dependencies during resolution in requested items subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ci2 = @account.catalog_items.reorder('id DESC').limit(1).offset(1).first
    ci3 = @account.catalog_items.reorder('id DESC').limit(1).offset(2).first
    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    item_ws_api_name2 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci2.entity_api_name, ci2.workspace.entity_api_name)
    item_ws_api_name3 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci3.entity_api_name, ci3.workspace.entity_api_name)
    ci1s, ci2s, ci3s = ci1.id.to_s, ci2.id.to_s, ci3.id.to_s

    r, o, s, t, u = Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)
    rn, on, sn, tn, un = "cf_#{r}_#{@account.id}", "cf_#{o}_#{@account.id}", "cf_#{s}_#{@account.id}", "cf_#{t}_#{@account.id}", "cf_#{u}_#{@account.id}"

    nf1 = Faker::Lorem.characters(number: 10); v1n = Faker::Lorem.characters(number: 10)
    nf1n = "cf_#{nf1}_#{@account.id}"; v1 = "#{nf1}::#{v1n}"
    nf2 = Faker::Lorem.characters(number: 10); v2n = Faker::Lorem.characters(number: 10)
    nf2n = "cf_#{nf2}_#{@account.id}"; v2 = "#{nf2}::#{v2n}"
    nf3 = Faker::Lorem.characters(number: 10); v3n = Faker::Lorem.characters(number: 10)
    nf3n = "cf_#{nf3}_#{@account.id}"; v3 = "#{nf3}::#{v3n}"

    ch1 = Faker::Lorem.characters(number: 10)
    ch1v = Faker::Lorem.characters(number: 10)
    ch1n = "#{tn}::#{ch1v}"
    ch1o = OpenStruct.new(id: ch1, value: ch1v, internal_name: ch1n)

    lv1 = Faker::Number.number(digits: 10)
    lv1n = Faker::Lorem.characters(number: 10)

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    expect(test_instance.safe_send(:cat_item_by_api_names, ci1.entity_api_name, InstanceManagement::Utils::NO_WS_API_NAME)).to be_eql([nil, nil])
    expect(test_instance.safe_send(:cat_item_by_api_names, ci3.entity_api_name, Faker::Lorem.characters(number: 5))).to be_eql([nil, nil])

    ticket_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(Faker::Lorem.characters(number: 10), '')
    expect(test_instance.safe_send(:ticket_field_by_api_names, ticket_ws_api_name)).to be_eql([nil, nil])

    ticket_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 5))
    expect(test_instance.safe_send(:ticket_field_by_api_names, ticket_ws_api_name)).to be_eql([nil, nil])

    ticket_ws_api_name = InstanceManagement::Utils.key_by_item_and_ws_api_names(Faker::Lorem.characters(number: 10), ws.entity_api_name)
    expect(test_instance.safe_send(:ticket_field_by_api_names, ticket_ws_api_name).first).to be_eql(nil)
    expect(test_instance.safe_send(:ticket_field_by_api_names, ticket_ws_api_name).last.try(:display_id)).to be_eql(ws.display_id)

    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by) do |arg|
      case arg[:api_name]
      when ci1.entity_api_name then ci1
      when ci2.entity_api_name then ci2
      end
    end

    allow(test_instance).to receive(:resolve_value) do |fv, _|
      case fv
      when lv1n then lv1
      end
    end

    allow(ci1).to receive(:flat_fields).and_return([
      OpenStruct.new(name: nf1n, entity_api_name: nf1, nested_fields: [
        OpenStruct.new(name: nf2n, entity_api_name: nf2),
        OpenStruct.new(name: nf3n, entity_api_name: nf3)
      ]),
      OpenStruct.new(name: on, entity_api_name: o),
      OpenStruct.new(name: rn, entity_api_name: r),
      OpenStruct.new(name: tn, entity_api_name: t, choices: [ch1o]),
      OpenStruct.new(name: un, entity_api_name: u, data_source: 1)])
    allow(ci2).to receive(:flat_fields).and_return([OpenStruct.new(name: sn, entity_api_name: s)])
    allow(test_instance).to receive(:resolve).and_return(nil)
    allow(test_instance).to receive(:resolve_catalog_field_value) do |v, _|
      case v
      when v1 then v1n
      when v2 then v2n
      when v3 then v3n
      when ch1n then ch1v
      end
    end
    allow_any_instance_of(Workspace).to receive(:all_ticket_fields_from_cache).and_return([])
    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([])
    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([])

    sd1 = {subconditions:
      {
        InstanceManagement::Utils.apply_not_transformed_mark(ci3s) =>
          [{name: rn, operator: 'is', value: Faker::Lorem.characters(number: 10), field_type: 'custom_dropdown', marker: :a}],
        item_ws_api_name1 =>
          [
            {name: r, operator: 'is_not', value: 'due_by', rhs_field_type: 'date_time', rhs_parent_value: 'alert', marker: :a,
              rhs_multilevel_key: 'Primary Alert Fields', rhs_multilevel_label: 'Primary Alert Fields.Due date', field_type: 'custom_date'},
            {name: InstanceManagement::Utils.apply_not_transformed_mark(rn), operator: 'is_not', value: 'due_by', rhs_field_type: 'date_time', rhs_parent_value: 'alert', marker: :z,
              rhs_multilevel_key: 'Primary Alert Fields', rhs_multilevel_label: 'Primary Alert Fields.Due date', field_type: 'custom_date'},

            {name: s, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule', marker: :b,
              nested_rules: [{name: nf2, value: v2}, {name: nf3, value: v3}]},
            {name: nf1, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule', marker: :c,
              nested_rules: [{name: InstanceManagement::Utils.apply_not_transformed_mark(nf2n), value: v2}, {name: nf3, value: v3}]},
            {name: nf1, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule', marker: :d,
              nested_rules: [{name: s, value: v2}, {name: nf3, value: v3}]},

            {name: s, operator: 'includes', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_lookup_bigint', getter: 'lookup_field',
              data_source: 'locations', marker: :e},
            {name: s, operator: 'is', value: Faker::Lorem.characters(number: 10), field_type: 'custom_dropdown', marker: :f},

            {name: s, operator: 'includes_any', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_multi_lookup', getter: 'lookup_field',
              data_source: "bo_#{Faker::Number.number(digits: 5)}", bo_api_name: Faker::Lorem.characters(number: 10), marker: :g},
            {name: r, operator: 'includes_any', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_multi_lookup', getter: 'lookup_field',
              data_source: "bo_#{Faker::Number.number(digits: 5)}", bo_api_name: Faker::Lorem.characters(number: 10), marker: :h},
            {name: r, operator: 'includes_any', value: [Faker::Lorem.characters(number: 10)], field_type: 'custom_multi_lookup', getter: 'lookup_field',
              data_source: "bo_#{Faker::Number.number(digits: 5)}", marker: :y},

            {name: s, operator: 'is', value: Faker::Lorem.characters(number: 10), sr_fields: {item_ws_api_name2 => {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date', marker: :i},
            {name: r, operator: 'is', value: Faker::Lorem.characters(number: 10), sr_fields: {item_ws_api_name2 => {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: InstanceManagement::Utils.apply_not_transformed_mark(ci2s), field_type: 'custom_date', marker: :j},
            {name: r, operator: 'is', value: Faker::Lorem.characters(number: 10), sr_fields: {item_ws_api_name2 => {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name3, field_type: 'custom_date', marker: :k},
            {name: r, operator: 'is', value: r, sr_fields: {item_ws_api_name2 => {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date', marker: :l},
            {name: r, operator: 'is', value: s, sr_fields: {InstanceManagement::Utils.apply_not_transformed_mark(ci2s) =>
              {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date', marker: :m},
            {name: r, operator: 'is', value: s, sr_fields: {item_ws_api_name3 =>
              {'name' => Faker::Lorem.characters(number: 20), 'value' => Faker::Lorem.characters(number: 10)}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date', marker: :n},
            {name: r, operator: 'is', value: s, sr_fields: {item_ws_api_name2 => {'name' => Faker::Lorem.characters(number: 20), 'value' => r}},
              rhs_parent_value: 'service_request_fields', rhs_field_type: 'date', rhs_item_id: item_ws_api_name2, field_type: 'custom_date', marker: :o},

            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :p,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: InstanceManagement::Utils.apply_not_transformed_mark(rn), rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :q,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'ticket', marker: :r,
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'},

            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :s,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: InstanceManagement::Utils.apply_not_transformed_mark(rn), rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :t,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'requester', marker: :u,
              rhs_multilevel_key: 'User Fields', rhs_multilevel_label: 'User Fields.date', field_type: 'custom_date'},

            {name: s, operator: 'is', value: r, rhs_field_type: 'date', rhs_parent_value: 'task', marker: :v,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: InstanceManagement::Utils.apply_not_transformed_mark(rn), rhs_field_type: 'date', rhs_parent_value: 'task', marker: :w,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'},
            {name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'task', marker: :x,
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'},

            {name: t, operator: 'is', value: ch1n, marker: :aa},
            {name: u, operator: 'is', value: lv1n, marker: :ab},
            {name: InstanceManagement::Utils.apply_not_transformed_mark(u), operator: 'is', value: lv1, marker: :ac},
          ]}}

    test_instance.safe_send(:resolve_requested_catalog_items, sd1)

    dg1 = sd1.dig(:subconditions, ci1s) || []
    [
      sd1.dig(:subconditions, ci3s, 0, :name) == rn,
      dg1.detect { |h| h[:marker] == :a && h[:name] == rn },
      dg1.detect { |h| h[:marker] == :z && h[:name] == rn },

      dg1.detect { |h| h[:marker] == :b && h[:name] == s },
      dg1.detect { |h| h[:marker] == :c && h[:nested_rules].detect { |f| f[:name] == nf2n }.present? },
      dg1.detect { |h| h[:marker] == :d && h[:nested_rules].detect { |f| f[:name] == s }.present? },

      dg1.detect { |h| h[:marker] == :e && h[:name] == s },
      dg1.detect { |h| h[:marker] == :f && h[:name] == s },

      dg1.detect { |h| h[:marker] == :g && h[:name] == s },
      dg1.detect { |h| h[:marker] == :h && h[:name] == rn && !h.key?(:bo_api_name) },
      dg1.detect { |h| h[:marker] == :y && h[:name] == rn },

      dg1.detect { |h| h[:marker] == :i && h[:name] == s },
      dg1.detect { |h| h[:marker] == :j && h[:name] == rn && h[:rhs_item_id] == ci2s },
      dg1.detect { |h| h[:marker] == :k && h[:name] == rn && h[:rhs_item_id] == item_ws_api_name3 },
      dg1.detect { |h| h[:marker] == :l && h[:name] == rn && h[:value] == r },
      dg1.detect { |h| h[:marker] == :m && h[:name] == rn && h[:value] == sn && h[:sr_fields].key?(ci2s) },
      dg1.detect { |h| h[:marker] == :n && h[:name] == rn && h[:value] == sn && h[:sr_fields].key?(item_ws_api_name3) },
      dg1.detect { |h| h[:marker] == :o && h.dig(:sr_fields, ci2s, 'value') == r },

      dg1.detect { |h| h[:marker] == :p && h[:name] == s },
      dg1.detect { |h| h[:marker] == :q && h[:name] == rn && h[:value] == rn },
      dg1.detect { |h| h[:marker] == :r && h[:name] == rn && h[:value] == s },

      dg1.detect { |h| h[:marker] == :s && h[:name] == s },
      dg1.detect { |h| h[:marker] == :t && h[:name] == rn && h[:value] == rn },
      dg1.detect { |h| h[:marker] == :u && h[:name] == rn && h[:value] == s },

      dg1.detect { |h| h[:marker] == :v && h[:name] == s },
      dg1.detect { |h| h[:marker] == :w && h[:name] == rn && h[:value] == rn },
      dg1.detect { |h| h[:marker] == :x && h[:name] == rn && h[:value] == s },

      dg1.detect { |h| h[:marker] == :aa && h[:name] == tn && h[:value] == ch1v },
      dg1.detect { |h| h[:marker] == :ab && h[:name] == un && h[:value] == lv1 },
      dg1.detect { |h| h[:marker] == :ac && h[:name] == u },
    ].each do |c|
      expect(c).to be_truthy
    end
  end

  it 'should raise on missing dependencies during resolution in requested items subconditions of condition nodes' do
    ws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    ci1 = @account.catalog_items.reorder('id DESC').limit(1).offset(0).first
    ci2 = @account.catalog_items.reorder('id DESC').limit(1).offset(1).first
    ci3 = @account.catalog_items.reorder('id DESC').limit(1).offset(2).first
    item_ws_api_name1 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci1.entity_api_name, ci1.workspace.entity_api_name)
    item_ws_api_name3 = InstanceManagement::Utils.key_by_item_and_ws_api_names(ci3.entity_api_name, ci3.workspace.entity_api_name)
    ci3s = ci3.id.to_s

    r = Faker::Lorem.characters(number: 10)
    rn = "cf_#{r}_#{@account.id}"
    o = Faker::Lorem.characters(number: 10)
    on = "cf_#{o}_#{@account.id}"
    s = Faker::Lorem.characters(number: 10)
    sn = "cf_#{s}_#{@account.id}"
    nf1 = Faker::Lorem.characters(number: 10); v1n = Faker::Lorem.characters(number: 10)
    nf1n = "cf_#{nf1}_#{@account.id}"; v1 = "#{nf1}::#{v1n}"
    nf2 = Faker::Lorem.characters(number: 10); v2n = Faker::Lorem.characters(number: 10)
    nf2n = "cf_#{nf2}_#{@account.id}"; v2 = "#{nf2}::#{v2n}"
    nf3 = Faker::Lorem.characters(number: 10); v3n = Faker::Lorem.characters(number: 10)
    nf3n = "cf_#{nf3}_#{@account.id}"; v3 = "#{nf3}::#{v3n}"

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    assoc = @account.catalog_items.none
    allow_any_instance_of(Account).to receive(:catalog_items).and_return(assoc)
    allow_any_instance_of(Workspace).to receive(:catalog_items).and_return(assoc)
    allow(assoc).to receive(:find_by) do |arg|
      case arg[:api_name]
      when ci1.entity_api_name then ci1
      when ci2.entity_api_name then ci2
      end
    end
    allow(ci1).to receive(:flat_fields).and_return([
      OpenStruct.new(name: nf1n, entity_api_name: nf1, nested_fields: [
        OpenStruct.new(name: nf2n, entity_api_name: nf2),
        OpenStruct.new(name: nf3n, entity_api_name: nf3)
      ]),
      OpenStruct.new(name: on, entity_api_name: o),
      OpenStruct.new(name: rn, entity_api_name: r)])
    allow(ci2).to receive(:flat_fields).and_return([OpenStruct.new(name: sn, entity_api_name: s)])
    allow(test_instance).to receive(:resolve).and_return(nil)
    allow(test_instance).to receive(:resolve_catalog_field_value) do |v, _|
      case v
      when v1 then v1n
      when v2 then v2n
      when v3 then v3n
      end
    end
    allow_any_instance_of(Workspace).to receive(:all_ticket_fields_from_cache).and_return([])
    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([])
    allow_any_instance_of(Account).to receive(:task_fields_from_cache).and_return([])
    allow(test_instance).to receive(:selective_sync?).and_return(true)

    sd1 = {subconditions:
            {item_ws_api_name1 => [{name: s, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule',
              nested_rules: [{name: nf2, value: v2}, {name: nf3, value: v3}]}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    sd1 = {subconditions:
            {item_ws_api_name1 => [{name: nf1, operator: 'is', field_type: 'nested_field', value: v1, rule_type: 'nested_rule',
              nested_rules: [{name: s, value: v2}, {name: nf3, value: v3}]}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    sd1 = {subconditions:
            {item_ws_api_name1 => [{name: r, operator: 'is', value: InstanceManagement::Utils.key_by_item_and_ws_api_names(s, ws.entity_api_name), rhs_field_type: 'date', rhs_parent_value: 'ticket',
              rhs_multilevel_key: 'Ticket Fields', rhs_multilevel_label: 'Ticket Fields.date', field_type: 'custom_date'}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    sd1 = {subconditions:
            {item_ws_api_name1 => [{name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'task',
              rhs_multilevel_key: 'Task Fields', rhs_multilevel_label: 'Task Fields.date', field_type: 'custom_date'}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    sd1 = {subconditions:
            {item_ws_api_name1 => [{name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'requester',
              rhs_multilevel_key: 'Requester Fields', rhs_multilevel_label: 'Requester Fields.date', field_type: 'custom_date'}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    sd1 = {subconditions:
            {item_ws_api_name3 => [{name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'requester',
              rhs_multilevel_key: 'Requester Fields', rhs_multilevel_label: 'Requester Fields.date', field_type: 'custom_date'}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)

    allow(test_instance).to receive(:workspace_config_migration?).and_return(true)
    sd1 = {subconditions:
            {ci3s => [{name: r, operator: 'is', value: s, rhs_field_type: 'date', rhs_parent_value: 'requester',
              rhs_multilevel_key: 'Requester Fields', rhs_multilevel_label: 'Requester Fields.date', field_type: 'custom_date'}]}}
    expect { test_instance.safe_send(:resolve_requested_catalog_items, sd1) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)
    test_instance.unstub(:workspace_config_migration?)
  end

  it 'LFU should clean up empty DLLs | subconditions of condition nodes' do
    test_instance = ::Utils::Lfu.new(3)
    test_instance.inspect
    test_instance.get(:a)
    expect(test_instance.instance_variable_get('@nodes').empty?).to be_eql(true)
    expect(test_instance.instance_variable_get('@freq').empty?).to be_eql(true)

    test_instance.put(:a, 'a1')
    expect(test_instance.instance_variable_get('@min')).to be_eql(0)
    expect(test_instance.instance_variable_get('@nodes').size).to be_eql(1)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(true)

    r = test_instance.get(:a)
    expect(r).to be_eql('a1')
    expect(test_instance.instance_variable_get('@min')).to be_eql(1)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(false)
    expect(test_instance.instance_variable_get('@freq').key?(1)).to be_eql(true)

    test_instance.get(:a)
    expect(test_instance.instance_variable_get('@min')).to be_eql(2)
    expect(test_instance.instance_variable_get('@freq').key?(1)).to be_eql(false)
    expect(test_instance.instance_variable_get('@freq').key?(2)).to be_eql(true)

    test_instance.put(:a, 'a2')
    expect(test_instance.get(:a)).to be_eql('a2')
    expect(test_instance.instance_variable_get('@min')).to be_eql(4)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(false)

    test_instance.put(:b, 'b1')
    expect(test_instance.instance_variable_get('@min')).to be_eql(0)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(true)

    test_instance.put(:c, 'c1')
    expect(test_instance.instance_variable_get('@min')).to be_eql(0)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(true)

    test_instance.put(:d, 'd1')
    expect(test_instance.instance_variable_get('@min')).to be_eql(0)
    expect(test_instance.instance_variable_get('@freq').key?(0)).to be_eql(true)
    expect(test_instance.instance_variable_get('@nodes').key?(:b)).to be_eql(false)
  end

  it 'should transform set_requester and set_request_for actions' do
    tl = ::Utils::TaggedLogger
    ut = InstanceManagement::Utils
    ci = @account.catalog_items.reorder('id').first
    rf1 = Faker::Lorem.characters(number: 10)
    luf1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    uid = Faker::Number.number(digits: 5)
    ci_id = Faker::Number.number(digits: 5)
    cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cif2 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cil1 = "#{ci.name}.#{Faker::Lorem.characters(number: 10)}"
    bo = OpenStruct.new(lego_fields: [])
    su = @account.system_user_from_cache
    su_id = su.try(:id).to_s

    test_instance = TicketEventWorkflowTransformer.new
    test_instance.node_context_data = {60001 => {bo: bo}}

    tests =
      [
        [100, {value: rf1, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]},
          {value: rf1, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]}],
        [115, {value: rf1, parent_type: 'reader', parent_value: '60002', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60002, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]},
          {value: rf1, parent_type: 'reader', parent_value: '60002', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60002, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]}],
        [125, {value: Va::Action::DEPARTMENT_HEAD},
          {value: Va::Action::DEPARTMENT_HEAD}],
        [150, {lookup_data: [luf1], value: []},
          {lookup_data: [ut.apply_not_transformed_mark(luf1)], value: []}],
        [175, {value: cif1,
            sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif1}]}},
          {value: ut.apply_not_transformed_mark(cif1),
            sr_lookup_fields: {ut.key_by_item_and_ws_api_names(ci.api_name, ci.workspace.api_name) => [{'name' => cil1, 'value' => ut.apply_not_transformed_mark(cif1)}]}}],
        [200, {value: cif2,
          sr_lookup_fields: {ci_id => [{'name' => cil1, 'value' => cif2}]}},
          {value: ut.apply_not_transformed_mark(cif2),
            sr_lookup_fields: {ut.apply_not_transformed_mark(ci_id) => [{'name' => cil1, 'value' => ut.apply_not_transformed_mark(cif2)}]}}],
        [225, {value: uid},
          {direct_user: true, value: ut.apply_not_transformed_mark(uid)}],
        [230, {value: su_id},
          {direct_user: true, value: su.try(:api_name).to_s}],
      ]

    tests.each do |case_no, input, expected|
      tl.info("case = #{case_no} | input = #{input}", 'TransformSetReq', sout: 1)

      actual = test_instance.safe_send(:transform_set_requester, input)
      expect(actual).to eq(expected)
    end
  end

  it 'should transform add_a_cc actions' do
    tl = ::Utils::TaggedLogger
    ci = @account.catalog_items.reorder('id').first
    @user = add_new_user(@account)
    @user2 = add_new_user(@account)
    @user3 = add_new_user(@account)
    @user4 = add_new_user(@account)
    @user5 = add_new_user(@account)
    @rg = @account.requester_groups.create(name: "Test Requester Group", filter_data: {match_type: 'all', filters: [] })
    @rg.requesters << @user2
    @rg1 = @account.requester_groups.create(name: "Test Requester Group 1", filter_data: {match_type: 'all', filters: [] })
    @rg1.requesters << @user3
    @ag = create_group(@account)
    @ag.agent_groups.create(user_id: @user2.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
    @ag1 = create_group(@account)
    @ag1.agent_groups.create(user_id: @user5.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
    # Letter prefix: add_a_cc values go through User lookup; a bare alphanumeric string can match
    # another user id via DB coercion (e.g. MySQL leading digits) and flake as system-noreply api_name.
    rf1 = "rf#{Faker::Lorem.characters(number: 8)}"
    luf1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cil1 = "#{ci.name}.#{Faker::Lorem.characters(number: 10)}"

    test_instance = TicketEventWorkflowTransformer.new

    tests =
      [
        [100, [{name: 'add_a_cc' , external_emails: "example1@test.com"}], [{name: 'add_a_cc' , external_emails: "example1@test.com"}]],
        [125, [{name: 'add_a_cc' , value: Va::Action::DEPARTMENT_HEAD.to_s}], [{name: 'add_a_cc' , value: Va::Action::DEPARTMENT_HEAD.to_s}]],
        [150, [{name: 'add_a_cc', lookup_data: [luf1], value: []}], [{name: 'add_a_cc', lookup_data: [luf1], value: []}]],
        [175, [{name: 'add_a_cc', sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif1}]}, value: []}],
         [{name: 'add_a_cc' , sr_lookup_fields: {ci.api_name => [{'name' => cil1, 'value' => cif1}]}, value: []}]],
        [200, [{name: "add_a_cc", value: @user.id.to_s, rg_list: @rg.id.to_s, ag_list: @ag.id.to_s}],
         [{name: "add_a_cc", value: @user.api_name, rg_list: @rg.api_name, ag_list: @ag.api_name}]],
        [225, [{name: "add_a_cc", value: [@user2.id.to_s, @user3.id.to_s, rf1], readers: [{"id" => "R1", "node_id" => 60001, "value" => rf1, "name" => "R1.#{rf1}", "parent" => "reader"}], rg_list: [@rg.id.to_s, @rg1.id.to_s], ag_list: [@ag.id.to_s, @ag1.id.to_s]}],
         [{name: "add_a_cc", value: [@user2.api_name, @user3.api_name, rf1], readers: [{"id" => "R1", "node_id" => 60001, "value" => rf1, "name" => "R1.#{rf1}", "parent" => "reader"}], rg_list: [@rg.api_name, @rg1.api_name], ag_list: [@ag.api_name, @ag1.api_name]}]]
      ]
    tests.each do |case_no, node_data, expected|
      tl.info("case = #{case_no} | input = #{node_data}", 'TransformAddCC', sout: 1)
      test_instance.transform_node_data(node_data)
      expect(node_data).to match_array(expected)
    end
  end

  it 'should resolve add_a_cc actions' do
    tl = ::Utils::TaggedLogger
    @user = add_new_user(@account)
    @user2 = add_new_user(@account)
    @user3 = add_new_user(@account)
    @user4 = add_new_user(@account)
    @user5 = add_new_user(@account)
    @rg = @account.requester_groups.create(name: "Test Requester Group", filter_data: {match_type: 'all', filters: [] })
    @rg.requesters << @user2
    @rg1 = @account.requester_groups.create(name: "Test Requester Group 1", filter_data: {match_type: 'all', filters: [] })
    @rg1.requesters << @user3
    @ag = create_group(@account)
    @ag.agent_groups.create(user_id: @user2.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
    @ag1 = create_group(@account)
    @ag1.agent_groups.create(user_id: @user5.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
    cut = Object.new.extend(Catalog::ItemHelper)
    ci = cut.safe_send(:create_service_item, @account.catalog_categories.first.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    ci.fields = [cut.get_field({type: :custom_big_number, label: Faker::Name.first_name})]
    ci.save
    luf1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cil1 = "#{ci.name}.#{Faker::Lorem.characters(number: 10)}"
    rf1 = Faker::Lorem.characters(number: 10)

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    tests =
      [
        [100, [{name: 'add_a_cc' , external_emails: "example1@test.com"}], [{name: 'add_a_cc' , external_emails: "example1@test.com"}]],
        [125, [{name: 'add_a_cc' , value: Va::Action::DEPARTMENT_HEAD.to_s}], [{name: 'add_a_cc' , value: Va::Action::DEPARTMENT_HEAD.to_s}]],
        [150, [{name: 'add_a_cc', lookup_data: [luf1], value: []}], [{name: 'add_a_cc', lookup_data: [luf1], value: []}]],
        [175, [{name: 'add_a_cc' , sr_lookup_fields: {ci.api_name => [{'name' => cil1, 'value' => cif1}]}, value: []}],
         [{name: 'add_a_cc', sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif1}]}, value: []}]],
        [200, [{name: "add_a_cc", value: @user.api_name, rg_list: @rg.api_name, ag_list: @ag.api_name}],
         [{name: "add_a_cc", value: @user.id.to_s, rg_list: @rg.id.to_s, ag_list: @ag.id.to_s}]],
        [225, [{name: "add_a_cc", value: [@user2.api_name, @user3.api_name], readers: [{"id" => "R1", "node_id" => 60001, "value" => rf1, "name" => "R1.#{rf1}", "parent" => "reader"}]}],
         [{name: "add_a_cc", value: [@user2.id.to_s, @user3.id.to_s], readers: [{"id" => "R1", "node_id" => 60001, "value" => rf1, "name" => "R1.#{rf1}", "parent" => "reader"}]}]]
        ]

    tests.each do |case_no, node_data, expected|
      tl.info("case = #{case_no} | input = #{node_data}", 'ResolveAddCC', sout: 1)
      test_instance.resolve_node_data(node_data)
      expect(node_data).to match_array(expected)
    end
  end

  it 'should resolve set_requester and set_request_for actions' do
    tl = ::Utils::TaggedLogger
    ut = InstanceManagement::Utils
    u1 = @account.users.reorder('id').first
    cut = Object.new.extend(Catalog::ItemHelper)
    ci = cut.safe_send(:create_service_item, @account.catalog_categories.first.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    ci.fields = [cut.get_field({type: :custom_big_number, label: Faker::Name.first_name})]
    ci.save
    cif = ci.flat_fields.first
    rf1 = Faker::Lorem.characters(number: 10)
    luf = @account.ticket_fields.reorder('id').first
    luf1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    uid = Faker::Number.number(digits: 5).to_s
    ci_id = Faker::Number.number(digits: 5).to_s
    ci_an = Faker::Lorem.characters(number: 10)
    cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cif2 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
    cil1 = "#{ci.name}.#{Faker::Lorem.characters(number: 10)}"
    su = @account.system_user_from_cache
    su_id = su.try(:id).to_s

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    tests =
      [
        [100, {value: rf1, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
          readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]},
          {value: rf1, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: "R1.#{rf1}",
            readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => rf1, 'name' => "R1.#{rf1}", 'parent' => 'reader'}]}],
        [125, {value: Va::Action::DEPARTMENT_HEAD},
          {value: Va::Action::DEPARTMENT_HEAD}],
        [150, {lookup_data: [ut.apply_not_transformed_mark(luf1)], value: []},
          {lookup_data: [luf1], value: []}],
        [175, {lookup_data: [luf.entity_api_name], value: []},
          {lookup_data: [luf.name], value: []}],
        [200, {value: ut.apply_not_transformed_mark(cif1),
          sr_lookup_fields: {ut.key_by_item_and_ws_api_names(ci.api_name, ci.workspace.api_name) => [{'name' => cil1, 'value' => ut.apply_not_transformed_mark(cif1)}]}},
          {value: cif1,
              sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif1}]}}],
        [225, {value: ut.apply_not_transformed_mark(cif2),
          sr_lookup_fields: {ut.apply_not_transformed_mark(ci_id) => [{'name' => cil1, 'value' => ut.apply_not_transformed_mark(cif2)}]}},
          {value: cif2,
            sr_lookup_fields: {ci_id => [{'name' => cil1, 'value' => cif2}]}}],
        [250, {value: cif.entity_api_name,
          sr_lookup_fields: {ut.key_by_item_and_ws_api_names(ci.api_name, ci.workspace.api_name) => [{'name' => cil1, 'value' => cif.entity_api_name}]}},
          {value: cif.name,
            sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif.name}]}}],
        [255, {value: cif.entity_api_name,
          sr_lookup_fields: {ut.key_by_item_and_ws_api_names(ci_an, ci.workspace.api_name) => [{'name' => cil1, 'value' => cif.entity_api_name}]}},
          {value: cif.entity_api_name,
            sr_lookup_fields: {ci_an => [{'name' => cil1, 'value' => cif.entity_api_name}]}}],
        [275, {direct_user: true, value: ut.apply_not_transformed_mark(uid)},
          {value: uid}],
        [300, {direct_user: true, value: u1.entity_api_name},
          {value: u1.id.to_s}],
        [350, {direct_user: true, value: su.try(:api_name).to_s},
          {value: su_id}],
      ]

    tests.each do |case_no, input, expected|
      tl.info("case = #{case_no} | input = #{input}", 'ResolveSetReq', sout: 1)

      actual = test_instance.safe_send(:resolve_set_requester, input)
      expect(actual).to eq(expected)
    end
  end

  it 'should transform action nodes based on action_name conditions(set_requester, set_requester_for and add_a_cc)' do
    test_instance = TicketEventWorkflowTransformer.new
    u1 = @account.users.reorder('id').first
    cc_export_node_data = [{name: 'add_a_cc', value: u1.id.to_s}]
    test_instance.transform_node_data(cc_export_node_data.deep_dup)
    expect(cc_export_node_data.first[:name]).to eq('add_a_cc')

    requester_export_node_data = [{name: 'set_requester', value: u1.id.to_s}]
    test_instance.transform_node_data(requester_export_node_data.deep_dup)
    expect(requester_export_node_data.first[:name]).to eq('set_requester')

    test_object = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    cc_import_node_data = [{name: 'add_a_cc', value: u1.api_name}]
    test_object.resolve_node_data(cc_import_node_data.deep_dup)
    expect(cc_import_node_data.first[:name]).to eq('add_a_cc')

    requester_import_node_data = [{name: 'set_requester', value: u1.api_name}]
    test_object.resolve_node_data(requester_import_node_data.deep_dup)
    expect(requester_import_node_data.first[:name]).to eq('set_requester')
  end

  it 'should not transform records without api_name' do
    user = @account.users.last
    test_instance = Object.new.extend(::InstanceManagement::WorkflowExportConcern)
    allow(user).to receive(:entity_api_name).and_return(nil)
    allow(User).to receive(:find_by).and_return(user)
    expect(test_instance).to receive(:construct_dependency).with(nil, user.id, :UserConfiguration).and_return(user.id)
    test_instance.safe_send(:lookup_value_by_class, 'User', user.id)
  end

  it 'should look resolve ticket field from the correct workspace' do
    test_instance = Object.new.extend(::InstanceManagement::Modules::Concerns::WorkflowNodeImportConcern)

    gws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    gws.entity_api_name.blank? &&
      (gws.safe_send(:set_api_name) || 1) &&
      gws.update(api_name: gws.api_name)
    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    pws.entity_api_name.blank? &&
      (pws.safe_send(:set_api_name) || 1) &&
      pws.update(api_name: pws.api_name)
    tf = Helpdesk::TicketField.find_by(account_id: @account.id, field_type: 'default_category')
    tf.entity_api_name.blank? &&
      (tf.safe_send(:set_api_name) || 1) &&
      tf.update(api_name: tf.api_name)

    g = InstanceManagement::Utils.key_by_item_and_ws_api_names(tf.entity_api_name, gws.entity_api_name)
    p = InstanceManagement::Utils.key_by_item_and_ws_api_names(tf.entity_api_name, pws.entity_api_name)

    allow(test_instance).to receive(:workspace_config_migration?).and_return(true)
    allow(Workspace).to receive(:current).and_return(pws)
    allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(nil, gws)

    out1 = test_instance.safe_send(:ticket_field_by_api_names, g)
    out2 = test_instance.safe_send(:ticket_field_by_api_names, p)

    expect(out1).not_to be_blank
    expect(out1.last.try(:display_id)).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    expect(out2).not_to be_blank
    expect(out2.last.try(:display_id)).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  it 'should validate transform_add_note' do
    user = @account.agents.last.user
    node_data = {
      name: 'add_note',
      value_add_note0: ["Agent 1 M <#{user.email}>"],
      identity: 'add_note0'
    }

    test_instance = TicketEventWorkflowTransformer.new

    result = test_instance.safe_send(:transform_add_note, node_data)
    expect(result.present?).to eq(true)

    node_data = {
      name: 'add_note',
      value_add_note0: ["Agent 1 M <#{user.email}>"]
    }

    result = test_instance.safe_send(:transform_add_note, node_data)
    expect(result.present?).to eq(false)
  end

  it 'should validate resolve_add_watcher' do
    user = @account.agents.last.user
    node_data = {
      name: 'add_watcher',
      value: [
        user.api_name,
        'software_installation::adobe_illustrator_cc::cf_agent_lookup'
      ],
      sr_lookup_fields: {
        'software_installation::adobe_illustrator_cc' => [
          {
            name: 'Adobe Illustrator CC.agent lookup',
            value: 'software_installation::adobe_illustrator_cc::cf_agent_lookup'
          }
        ]
      }
    }
    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    expect(test_instance.safe_send(:unresolvable_node_data?, {}, :action)).to eq(false)
    expect(test_instance.safe_send(:unresolvable_node_data?, node_data, :action)).to eq(true)

    result = test_instance.safe_send(:resolve_add_watcher, node_data)

    expect(result.present?).to eq(true)

    node_data = {
      name: 'add_watcher',
      value: user.api_name
    }

    result = test_instance.safe_send(:resolve_add_watcher, node_data)

    expect(result.present?).to eq(true)

    node_data = {
      name: 'add_watcher',
      value: nil
    }

    result = test_instance.safe_send(:resolve_add_watcher, node_data)

    expect(result.present?).to eq(true)
  end

  it 'should handle resolve_add_watcher when value key is present or missing' do
    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new

    node_data_with_value = {
      name: 'add_watcher',
      value: 'agent_api_name'
    }

    expect(test_instance).to receive(:resolve_add_watcher_value).with('agent_api_name', []).and_return('resolved_agent_id')
    result = test_instance.safe_send(:resolve_add_watcher, node_data_with_value)
    expect(result[:value]).to eq('resolved_agent_id')

    node_data_without_value_key = {
      name: 'add_watcher',
      sr_lookup_fields: {
        'item_1' => [
          {
            name: 'Field 1',
            value: 'field_lookup_1'
          }
        ]
      }
    }

    expect(test_instance).not_to receive(:resolve_add_watcher_value)
    result = test_instance.safe_send(:resolve_add_watcher, node_data_without_value_key)
    expect(result.key?(:value)).to eq(false)
  end

  it 'should export and import user field successfully' do
    workflow_hash = {
      name: Faker::Name.name, description: '',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      workspace_id: 1,
      events: [{
                 wf_node: 1,
                 data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                 flow: { 1 => 20001, 20001 => {1 => 40001} }, label: 'State impact',
                 workspace_id: 1,
                 nodes: [
                   filter_hash(20001, :any, 'requester', 'name', 'is', 'test', 'requester name'),
                   action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                 ]
      }]
    }
    wf = create_consolidated_workflow(workflow_hash)
    obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    res = obj.export(wf)
    api_name = wf.api_name
    wf.delete

    obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
    obj.source_account_id = Account.current.id
    obj.source_workspace = Workspace.current
    obj.import(nil, api_name, res)
    wf = Account.current.workflows.find_by(api_name: api_name)
    expect(wf.present?).to be_eql(true)
  end

  it 'should import parent and child workflows' do
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account
    @source_workspace = @source_account.workspaces.primary_workspace.make_current

    wn = Faker::Lorem.characters(number: 20)
    dwn = Faker::Lorem.characters(number: 20)

    model_hash = {additional_config: "---\n1:\n  :c: '1'\n  :r: '1'\n40001:\n  :c: '2'\n  :r: '1'\n", child_workflow: {additional_config: "---\n1:\n  :c: '1'\n  :r: '1'\n40001:\n  :c: '2'\n  :r: '1'\n", description: '',
      events: [{additional_config: nil, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'update'}]}, flow: "---\n1: 40001\n", label: 'Ticket is updated ', nodes: [{additional_config: nil,
      data: {target: 'ticket', actions: [{name: 'impact', value: '1'}]}, label: 'Set impact as low ', wf_node: 40001}], wf_node: 1}], module_id: 1, name: wn, position: 1, status: 3, workflow_type: nil}, description: "",
      events: [{additional_config: nil, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'update'}]}, flow: "---\n1: 40001\n", label: 'Ticket is updated ', nodes: [{additional_config: nil,
      data: {target: 'ticket', actions: [{name: 'impact', value: '1'}]}, label: 'Set impact as low ', wf_node: 40001}], wf_node: 1}], module_id: 1, name: wn, position: 1, status: 1, workflow_type: nil}

    draft_model_hash = {additional_config: "---\n1:\n  :c: '1'\n  :r: '1'\n40001:\n  :c: '2'\n  :r: '1'\n", child_workflow: {}, description: '',
      events: [{additional_config: nil, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'update'}]}, flow: "---\n1: 40001\n",
      label: 'Ticket is updated ', nodes: [{additional_config: nil, data: {target: 'ticket', actions: [{name: 'impact', value: '1'}]},
      label: 'Set impact as low ', wf_node: 40001}], wf_node: 1}], module_id: 1, name: dwn, position: 1, status: 3, workflow_type: nil}

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(test_instance).to receive(:selective_sync?).and_return(true)
    allow(test_instance).to receive(:resolve_workflow_data).and_return(nil)
    expect do
      test_instance.safe_send(:import, nil, wn, model_hash.deep_dup, {})
    end.not_to raise_error
    test_instance.unstub(:selective_sync?)
    test_instance.unstub(:resolve_workflow_data)

    @source_workspace = @source_account.workspaces.primary_workspace.make_current
    np = @source_workspace.workflows.find_by(name: wn, status: Workflow::STATES[:active])
    nc = @source_workspace.workflows.find_by(name: wn, status: Workflow::STATES[:draft])
    expect(np).to be_truthy
    expect(nc).to be_truthy

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(test_instance).to receive(:resolve_workflow_data).and_return(nil)
    expect do
      test_instance.safe_send(:import, nil, wn, model_hash.deep_dup, {})
    end.not_to raise_error
    test_instance.unstub(:resolve_workflow_data)

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(test_instance).to receive(:resolve_workflow_data).and_return(nil)
    expect do
      test_instance.safe_send(:import, nil, dwn, draft_model_hash.deep_dup, {})
    end.not_to raise_error
    test_instance.unstub(:resolve_workflow_data)

    test_instance = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
    allow(test_instance).to receive(:resolve_workflow_data).and_return(nil)
    expect do
      test_instance.safe_send(:import, nil, dwn, draft_model_hash.deep_dup, {})
    end.not_to raise_error
    test_instance.unstub(:resolve_workflow_data)
  end

  private

  def successful_import_model
    create_workflow(Workflow::STATES[:active], 1)
  end

  def create_department
    dep = FactoryBot.build(:itil_department, account_id: Account.current.id)
    dep.api_name = dep.name
    dep.save(validate: false)
    dep
  end

  def expected_keys
    %i[name description additional_config events subflow_defs last_updated_user_id module_id parent_id status workflow_type child_workflow position activated_at activated_by deactivated_at deactivated_by]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_workflow(Workflow::STATES[:draft])
  end

  def get_business_object_id
    bo = create_business_object
    bo.id
  end

  def create_business_object
    business_object = Account.current.business_objects.new(bo_params)
    field_types = %i(text data date_time paragraph auto_complete number)
    lego_entity = LegoEntityFaker.lego_entity(field_types)
    lego_fields = [lego_field_with_co_lookup]
    lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
    business_object.lego_entity_id = lego_entity.id
    business_object.save
    business_object.instance_variable_set('@lego_entity', lego_entity)
    allow_any_instance_of(Itil::BusinessObject).to receive(:lego_fields).and_return(lego_entity.fields)
    business_object
  end

  def bo_params
    {
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    }
  end

  def lego_field_with_co_lookup
    LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'custom_object_id' => Faker::Number.number(digits: 2),
      'related_entity_id' => Faker::Number.number(digits: 5).to_i
    })
  end

  def create_workflow(status, position = nil, workspace = Workspace.primary_workspace, account = @account)
    dropdown_field = create_dropdown_field({ account: account, workspace_id: workspace.display_id }).name
    text_field = create_custom_text_field(options: {account: account, workspace_id: workspace.display_id }).name
    create_ticket_field_mapping(account.id, { workspace_id: workspace.display_id })
    clear_all_ws_ticket_field_cache(account)

    category = create_service_category(nil, workspace_id: workspace.display_id)
    service_item = create_service_item_with_lookup_fields(category.id, {workspace_id: workspace.display_id })
    service_item_with_nested_fields = create_service_item_with_custom_nested_fields(category.id, {workspace_id: workspace.display_id })
    service_item_with_dropdown = create_service_item_with_custom_dropdown_fields(category.id, {workspace_id: workspace.display_id })

    workflow_hash = {
      name: 'ticket is created', description: 'IM testing',
      status: status, position: position, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{"name": "ticket_action", "value": "create"} , {"name": "requested_item_added", "value": service_item.id}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001, 0 => 40002 }, 40001 => 20002, 40002 => 40003, 40003 => 40004, 40004 => 40005, 40005 => 60001, 60001 => 60002, 60002 => 40006 }, label: 'State changed',
                   nodes: [
                           {
                               label: 'test field is test', wf_node: 20001,
                               data: {all: [{evaluate_on: 'ticket', name: text_field, operator: 'is', value: 'text', field_type: 'custom_text'},
                                            {
                                              evaluate_on: '60001',
                                              name: 'location',
                                              parent_type: 'reader',
                                              parent_value: '60001',
                                              multilevel_key: 'R1 - reader_data',
                                              multilevel_label: 'R1.location',
                                              operator: 'is',
                                              value: '43736',
                                              is_enhanced_reader_field: 'true',
                                              field_type: 'custom_dropdown'
                                            }]
                                      }
                           },
                           {
                              label: 'requested items subconditions', wf_node: 20002,
                              data: {all: [ requested_catalog_item_conditions(service_item, service_item_with_nested_fields, service_item_with_dropdown) ]}
                           },
                           {
                               label: 'Set dropdown_field', wf_node: 40001,
                               data: {target: 'ticket', actions: [
                                {name: dropdown_field, value: 'First Choice', field_type: 'custom_dropdown'}, add_task_action()]}
                           },
                           {
                              label: 'send_email_to', wf_node: 40002,
                              data: {target: 'ticket', actions: [send_email_to_action(service_item)]}
                           },
                           {
                              label: 'send_email_to', wf_node: 40003,
                              data: {target: 'ticket', actions: [ update_ticket_dueby(service_item)]}
                           },
                           {
                              label: 'send_approval_mail', wf_node: 40004,
                              data: {target: 'ticket', actions: [ send_approval_mail(service_item)]}
                           },
                           {
                              label: 'set lookup field value in child ticket', wf_node: 40005,
                              data: {target: 'associated_child_tickets', actions: [{ name: 'lf_bigint_03', value: '789', field_type: 'custom_lookup', setter: 'update_to_lf'}]}
                           },
                           {
                              label: 'Read from service item approvals',
                              wf_node: 60001,
                              data: {
                                  "all": [
                                      {
                                          "name": "bo_display_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "it240628160428_number_1160003917"
                                      },
                                      {
                                          "name": "ticket_category",
                                          "operator": "is",
                                          "field_type": "nested_field",
                                          "value": "category",
                                          "rule_type": "nested_rule",
                                          "nested_rules": [
                                              {
                                                  "name": "sub_category",
                                                  "value": "",
                                                  "column_name": "sub_category"
                                              },
                                              {
                                                  "name": "item_category",
                                                  "value": "",
                                                  "column_name": "item_category"
                                              }
                                          ],
                                          "parent_value": "ticket_fields",
                                          "nested_label": "Category"
                                      },
                                      {
                                          "name": "ticket_main_drop",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "sec_auto_drop_1160003917",
                                          "field_type": "custom_dropdown"
                                      },
                                      {
                                          "name": "sec_auto_drop",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "source",
                                          "field_type": "custom_dropdown"
                                      },
                                      {
                                          "name": "sec_auto_drop",
                                          "operator": "is",
                                          "parent_value": "reader",
                                          "value": "R1.sec_auto_drop"
                                      },
                                      {
                                          "name": "sec_auto_dependent",
                                          "operator": "is",
                                          "field_type": "nested_field",
                                          "value": "#{service_item_with_nested_fields.fields.first.name}",
                                          "rule_type": "nested_rule",
                                          "nested_rules": [
                                              {
                                                  "name": "#{service_item_with_nested_fields.fields.first.name}",
                                                  "value": "",
                                                  "column_name": "#{service_item_with_nested_fields.fields.first.name}"
                                              },
                                              {
                                                  "name": "#{service_item_with_nested_fields.fields.last.name}",
                                                  "value": "",
                                                  "column_name": "#{service_item_with_nested_fields.fields.last.name}"
                                              }
                                          ],
                                          "parent_value": "service_request_fields",
                                          "item_id": service_item_with_nested_fields.id,
                                          "field_id": "#{service_item_with_nested_fields.fields.first.id}",
                                          "nested_label": "Service Request Fields.firstlevel240628160428"
                                      },
                                      {
                                          "name": "sec_auto_dependent",
                                          "operator": "is",
                                          "field_type": "nested_field",
                                          "value": "#{service_item_with_nested_fields.fields.first.name}",
                                          "parent_value": "service_request_fields",
                                          "item_id": 123412312,
                                          "field_id": "#{service_item_with_nested_fields.fields.first.id}",
                                          "nested_label": "Service Request Fields.firstlevel240628160428"
                                      },
                                      {
                                          "name": "sec_auto_dependent",
                                          "operator": "is",
                                          "field_type": "nested_field",
                                          "value": "#{service_item_with_nested_fields.fields.first.name}",
                                          "parent_value": "service_request_fields",
                                          "item_id": service_item_with_nested_fields.id,
                                          "field_id": "random",
                                          "nested_label": "Service Request Fields.firstlevel240628160428"
                                      },
                                      {
                                          "name": "sec_auto_drop",
                                          "operator": "is",
                                          "value": "53",
                                          "field_type": "custom_dropdown"
                                      },
                                      {
                                          "name": "ticket_category",
                                          "operator": "is",
                                          "field_type": "nested_field",
                                          "value": "1",
                                          "rule_type": "nested_rule",
                                          "nested_rules": [
                                              {
                                                  "name": "sub_category",
                                                  "value": "2",
                                                  "column_name": "sub_category"
                                              },
                                              {
                                                  "name": "item_category",
                                                  "value": "3",
                                                  "column_name": "item_category"
                                              }
                                          ],
                                          "nested_label": "Hardware"
                                      },
                                      {
                                          "name": "ticket_all_users",
                                          "operator": "is",
                                          "parent_value": "requested_for_fields",
                                          "value": "reporting_manager_id"
                                      },
                                       {
                                          "name": "ticket_all_users",
                                          "operator": "is",
                                          "parent_value": "requested_for_fields",
                                          "value": "email"
                                      },
                                      {
                                          "name": "location_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "msf_mloc_lookup_1160003915",
                                          "lookup_type": "locations"
                                      }
                                  ],
                              evaluate_on: get_business_object_id, evaluate_type: 'custom_objects', order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'}
                           },
                           {
                              label: 'Read from assets',
                              wf_node: 60003,
                              data: {
                                    all: [
                                      {
                                          "name": "display_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "associated_asset_ids"
                                      },
                                      {
                                          "name": "name",
                                          "operator": "is",
                                          "parent_value": "requester_fields",
                                          "value": "name"
                                      },
                                      {
                                          "name": "risk",
                                          "operator": "is",
                                          "parent_value": "reader",
                                          "value": "R2.risk"
                                      },
                                      {
                                        "name": "priority",
                                        "value": "req_drop",
                                        "parent_type": "reader",
                                        "parent_value": "60001",
                                        "multilevel_key": "R1",
                                        "multilevel_label": "R1.req_drop"
                                      },
                                      {
                                          "name": "asset_tag",
                                          "operator": "is",
                                          "parent_value": "service_request_fields",
                                          "value": "cftextbox2406281043411160003915",
                                          "item_id": service_item.id,
                                          "field_id": "f805cfdd-c2ff-4470-b551-1ff6cbc73922"
                                      },
                                      {
                                          "name": "ci_type_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "status"
                                      },
                                      {
                                          "name": "impact",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "status"
                                      },
                                      {
                                          "name": "description",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "description"
                                      },
                                      {
                                          "name": "location_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "msf_it240628104341_mlocation_1160003915",
                                          "lookup_type": "locations"
                                      },
                                      {
                                          "name": "department_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "department_id",
                                          "department_name": nil
                                      },
                                      {
                                          "name": "location_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "msf_mloc_lookup_1160003915",
                                          "lookup_type": "locations"
                                      },
                                      {
                                          "name": "location_id",
                                          "operator": "is",
                                          "parent_value": "ticket_fields",
                                          "value": "lf_loc_lookup_1160003915",
                                          "lookup_type": "locations"
                                      },
                                      {
                                          "name": "location_id",
                                          "operator": "is",
                                          "value": "53",
                                          "field_type": "custom_dropdown"
                                      }
                                  ],
                              meta_data: {},
                              sr_meta_data: {
                                "cftextbox2406281043411160003915": "TextBox240628104341"
                              },
                              evaluate_on: 'asset_fields', evaluate_type: 'assets', order_by: 'ASC', sort_by: 'bo_created_at', label_id: '3'}
                           },
                           {
                              label: 'send_approval_mail', wf_node: 40006,
                              data: {
                                target: "ticket",
                                actions: [
                                    {
                                        "name": "priority",
                                        "value": "req_drop",
                                        "parent_type": "reader",
                                        "parent_value": "60001",
                                        "multilevel_key": "R1",
                                        "multilevel_label": "R1.req_drop"
                                    }
                                ]
                              }
                           }
                       ]
               }]
    }
    workflow_hash[:workspace_id] = workspace.display_id if workspace
    create_consolidated_workflow(workflow_hash)
  end

  def model_dependency_list
    %w(Catalog::Item Catalog::Item Catalog::Item Helpdesk::TicketField Helpdesk::TicketField Cmdb::Location Catalog::ItemFormField Catalog::ItemFormField Catalog::ItemFormField Catalog::ItemFormField Catalog::ItemFormField Catalog::ItemFormField)
  end

  def new_model_data_with_dependency
    create_workflow(Workflow::STATES[:active], 1, Workspace.current, Account.current)
  end

  def versioning_enabled_module?
    true
  end

  def requested_catalog_item_conditions(sr_item, service_item_with_nested_fields, service_item_with_dropdown)
    nested_field = service_item_with_nested_fields.fields.first
    second_level_field = nested_field.fields.first
    third_level_field = second_level_field.fields.first

    {
      evaluate_on: 'ticket',
      name: 'requested_catalog_items',
      parent_value: "",
      multilevel_key: 'Ticket Fields',
      multilevel_label: 'Ticket Fields.Requested items',
      operator: 'includes_any',
      value: [sr_item.id, service_item_with_dropdown.id, service_item_with_nested_fields.id],
      subconditions: {
        "#{sr_item.id}" => [
          {
            name: "#{sr_item.fields.first.name}",
            operator: 'is',
            value: "23"
          },
          {
            name: "#{sr_item.fields.last.name}",
            operator: 'includes',
            value: [Account.current.users.last.id],
            field_type: 'custom_lookup_bigint',
            getter: 'lookup_field',
            data_source: 'agents'
          }
        ],
        "#{service_item_with_dropdown.id}" => [
          {
            name: "#{service_item_with_dropdown.fields.last.name}",
            operator: 'is',
            value: 'First Choice',
            field_type: 'custom_dropdown'
          },
          {
            name: "#{service_item_with_dropdown.fields.first.name}",
            operator: 'is',
            value: 'None',
            field_type: 'custom_dropdown'
          }
        ],
        "#{service_item_with_nested_fields.id}" => [
          {
            name: "#{nested_field.name}",
            operator: 'is',
            value: nested_field.choices.first.value,
            rule_type: 'nested_rule',
            nested_rules: [
              {
                name: second_level_field.name,
                value: second_level_field.choices.first.value
              },
              {
                name: third_level_field.name,
                value: third_level_field.choices.first.value
              }
            ],
            field_type: 'nested_field'
          },
          {
            name: "#{service_item_with_nested_fields.fields.last.name}",
            operator: 'is',
            value: 'cf_custom_date',
            rhs_field_type: 'date',
            rhs_parent_value: 'requester',
            rhs_multilevel_key: 'Requester Fields',
            rhs_multilevel_label: 'Requester Fields.custom date',
            field_type: 'custom_date'
          }
        ]
      }
    }
  end

  def send_email_to_action(sr_item)
    field = sr_item.fields.last
    {
      name: 'send_email_to',
      email_to: {
        'user' => [],
        'rg_list' => [],
        'sr_lookup_fields' => {
          "#{sr_item.id}" => [
            {
              name: "#{sr_item.name}.#{field.label}",
              value: field.name
            }
          ]
        },
        'external_emails' => [],
        'lookup_data' => []
      },
      email_subject: 'send email to',
      email_body: ''
    }
  end

  def update_ticket_dueby(sr_item)
    field = sr_item.fields.last
    {
      name: 'update_ticket_due_by',
      date_field: 'true',
      date_only: 'false',
      value: "#{field.name}",
      sr_fields: {
        "#{sr_item.id}" => {
          name: "#{sr_item.name}.#{field.label}",
          value: field.name
        }
      },
      parent_value: 'service_request_fields',
      item_id: "#{sr_item.id}"
    }
  end

  def send_approval_mail(sr_item)
    field = sr_item.fields.last
    {
      name: 'send_approval_mail',
      lookup_data: %w[lf msf_multi],
      value: [ '0', '-3', "#{field.name}"],
      sr_lookup_fields: {
        "#{sr_item.id}" => [
          {
            name: "#{sr_item.name}.#{field.label}",
            value: field.name
          }
        ]
      },
      approval_type: '1'
    }
  end

  def add_task_action
    text_field = create_task_field
    { name: "add_task", title: 'test', workspace_id: 2, note: Faker::Name.name, group_belongs: '', assign_to: '', notify_before: '', due_in: '1800', add_task0: "test", identity: 'add_task0', custom_field: { text_field.name => Faker::Name.name } }
  end

  def create_task_field(type = :custom_text)
    field_data = {
      label: Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.fetch(type),
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: []
    }
    Account.current.ticket_task_form.create_field(field_data, true)
  end

  def model_for_api_name(name = nil)
    prev_user = User.current
    User.reset_current
    wf_obj = Object.new.extend(WorkflowsHelper)
    params = { account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ticket'], name: name }
    ActsAsTenant.current_tenant = Account.current
    wf_obj.create_workflow(params)
  ensure
    prev_user&.make_current
  end

  def update_api_name_attribute(model)
    prev_user = User.current
    User.reset_current
    model.update(name: Faker::Name.name)
  ensure
    prev_user&.make_current
  end

  def model_scoper
    Workspace.current.ws_workflows.all_event_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).where('status in (?, ?) OR (status = ? AND parent_id is NULL)', Workflow::STATES[:active], Workflow::STATES[:inactive], Workflow::STATES[:draft])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
