# frozen_string_literal: true
require_relative '../spec_helper'
require Rails.root.join('spec/support/itil/catalog_item_helper.rb')

# ITILDesk-side integration coverage of the catalog-item ↔ checklist-template
# sandbox flow: dependency walk, export blueprint embed, and the bulk payload
# the importer POSTs to task-service for mapping CRUD.

IM_CONST = InstanceManagement::InternalInstanceConfig::Constants unless defined?(IM_CONST)

RSpec.describe 'Catalog item <-> Checklist template sandbox integration',
  type: :integration, instance_management: true do
  include Catalog::ItemHelper

  let!(:category) do
    Workspace.current.catalog_categories.last ||
      create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id)
  end
  let!(:catalog_item) { create_service_item(category.id, workspace_id: Workspace.current.display_id) }

  let!(:task_instance_service) do
    InstanceService.find_by(name: 'task_service_test') ||
      FactoryBot.create(:instance_service, name: 'task_service_test', is_remote: true, verified: true)
  end
  let!(:checklist_module_mapping) do
    InstanceServiceModuleMapping.find_by(module_config_name: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG) ||
      FactoryBot.create(
        :instance_service_module_mapping,
        instance_service_id: task_instance_service.id,
        module_name: 'ChecklistTemplate',
        module_config_name: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
        module_config_data: { global: false, remote: true, has_dependency: true },
        status: InstanceServiceModuleMapping.statuses[:active]
      )
  end
  let!(:catalog_item_config) do
    FactoryBot.create(
      :instance_configuration,
      account_id: Account.current.id,
      entity_id: catalog_item.id,
      entity_type: 'Catalog::Item',
      entity_api_name: catalog_item.api_name,
      module_type: 'CatalogItemConfiguration',
      title: catalog_item.name,
      workspace_api_name: Workspace.current.api_name
    )
  end
  let!(:checklist_template_config) do
    FactoryBot.create(
      :instance_configuration,
      account_id: Account.current.id,
      entity_id: 'CLT-1',
      entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
      entity_api_name: 'onboarding_template',
      module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
      title: 'Onboarding template',
      workspace_api_name: Workspace.current.api_name
    )
  end

  before do
    Workspace.primary_workspace.make_current
    allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return(
      { 'CatalogItemConfiguration' => { local: true } }
    )
  end

  def stub_fetch_mappings(mappings_rows)
    allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
      'checklist_template_mappings' => mappings_rows
    )
  end

  def mapping_row(template_api_name:, template_id: checklist_template_config.entity_id,
                  mapping_type: 'static', position: nil)
    row = {
      'mapping_type' => mapping_type,
      'checklist_template' => { 'id' => template_id, 'api_name' => template_api_name }
    }
    row['position'] = position if position
    row
  end

  describe 'links templates to service items as dependent entities' do
    it 'creates an InstanceConfigurationDependency row from the catalog item to each linked template',
       testID: 'TC-61808322,TC-61808323,TC-61808324,TC-61824236' do
      stub_fetch_mappings([
        mapping_row(template_api_name: 'onboarding_template')
      ])

      InstanceManagement::ComputeDependenciesWorker.new.perform(
        configuration_id: catalog_item_config.id,
        account_id: Account.current.id,
        acts_as_tenant: true
      )

      dep_ids = InstanceManagement::InstanceConfigurationDependency.where(
        configuration_id: catalog_item_config.id
      ).pluck(:dependent_configuration_id)

      expect(dep_ids).to include(checklist_template_config.id)
    end

    it 'registers a UserFieldConfiguration dependency for each cf_* requester field referenced in a dynamic mapping condition',
       testID: 'TC-61824518' do
      contact_field = instance_double('ContactField', name: 'cf_date02')
      contact_fields_relation = double('all_contact_fields')
      allow(contact_fields_relation).to receive(:index_by).and_return('cf_date02' => contact_field)
      allow(Account.current).to receive(:all_contact_fields).and_return(contact_fields_relation)

      stub_fetch_mappings([
        {
          'mapping_type' => 'dynamic',
          'checklist_template' => { 'id' => checklist_template_config.entity_id,
                                    'api_name' => 'onboarding_template' },
          'conditions' => {
            'all' => [
              { 'evaluate_on' => 'requester', 'name' => 'cf_date02',
                'operator' => 'is', 'value' => '2026-04-24', 'field_type' => 'date' }
            ]
          }
        }
      ])

      registered = []
      allow_any_instance_of(Catalog::ItemTransformer)
        .to receive(:construct_dependency) do |_inst, model, value, mod|
          registered << [model, value, mod]
          value.to_s
        end

      transformer = Catalog::ItemTransformer.new
      transformer.send(:transform_checklist_template_dependencies_from_mappings, catalog_item)

      expect(registered).to include([contact_field, 'cf_date02', :UserFieldConfiguration])
    end
  end

  describe 'entity_api_name on ChecklistTemplateConfiguration InstanceConfiguration rows' do
    let(:module_handler) { InstanceManagement::Modules::CatalogItemConfiguration.new }
    let(:posted_ops)     { [] }

    before do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
        'checklist_template_mappings' => []
      )
      allow(TaskManagement::Service).to receive(:new) do |action:, **kwargs|
        posted_ops.replace(kwargs[:checklist_template_mappings] || []) if action == :checklist_template_mappings
        double('TaskManagement::Service').tap do |svc|
          allow(svc).to receive(:call).and_return(svc)
          allow(svc).to receive(:success?).and_return(true)
          allow(svc).to receive(:error_message).and_return(nil)
        end
      end
    end

    def import_with_template_api_name(api_name)
      module_handler.safe_send(
        :apply_embedded_checklist_template_mappings_import!,
        catalog_item,
        [{ 'checklist_template_api_name' => api_name, 'mapping_type' => 'static', 'position' => 1 }]
      )
    end

    it 'tracks each task-service-generated long api_name verbatim per template (no truncation, no merge across creates)',
       testID: 'TC-61824525' do
      template_a_name = 'a' * 220
      template_a_config = FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: 'CLT-A',
        entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        entity_api_name: template_a_name,
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
        title: template_a_name,
        workspace_api_name: Workspace.current.api_name
      )
      expect(template_a_config).to be_persisted

      ct_rows = InstanceManagement::InstanceConfiguration.where(
        account_id: Account.current.id,
        workspace_api_name: Workspace.current.api_name,
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG
      )
      row_a = ct_rows.find_by(title: template_a_name)
      expect(row_a).to be_present
      expect(row_a.entity_api_name).to eq(template_a_name)
      expect(row_a.entity_api_name.length).to eq(220)

      template_b_name = "#{template_a_name}test"
      template_b_config = FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: 'CLT-B',
        entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        entity_api_name: template_b_name,
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
        title: template_b_name,
        workspace_api_name: Workspace.current.api_name
      )
      expect(template_b_config).to be_persisted

      ct_rows = InstanceManagement::InstanceConfiguration.where(
        account_id: Account.current.id,
        workspace_api_name: Workspace.current.api_name,
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG
      )
      row_b = ct_rows.find_by(title: template_b_name)
      expect(row_b).to be_present
      expect(row_b.entity_api_name).to eq(template_b_name)
      expect(row_b.entity_api_name.length).to eq(224)

      row_a.reload
      expect(row_a.entity_api_name).to eq(template_a_name)
      expect(row_a.entity_api_name.length).to eq(220)

      import_with_template_api_name(template_a_name)
      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include('checklist_template_id' => 'CLT-A')

      posted_ops.clear
      import_with_template_api_name(template_b_name)
      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include('checklist_template_id' => 'CLT-B')
    end

    it 'reuses the same entity_api_name on the recreated IM row after the original is deleted, with resolution pointing at the new template id',
       testID: 'TC-61824526' do
      original_api = checklist_template_config.entity_api_name
      original_id  = checklist_template_config.id
      title        = checklist_template_config.title

      checklist_template_config.destroy!
      expect(InstanceManagement::InstanceConfiguration.where(id: original_id)).to be_empty

      recreated_config = FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: 'CLT-9',
        entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        entity_api_name: original_api,
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
        title: title,
        workspace_api_name: Workspace.current.api_name
      )
      expect(recreated_config).to be_persisted
      expect(recreated_config.entity_api_name).to eq(original_api)
      expect(recreated_config.entity_id).to eq('CLT-9')

      import_with_template_api_name(original_api)
      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include('checklist_template_id' => 'CLT-9')

      posted_ops.clear
      import_with_template_api_name(original_api)
      recreated_config.reload
      expect(recreated_config.entity_api_name).to eq(original_api)
      expect(posted_ops.first).to include('checklist_template_id' => 'CLT-9')
    end
  end

  describe 'retains checklist_template_mappings during account clone' do
    it 'embeds the mapping rows in Catalog::ItemBlueprint :config_export (the clone export payload)',
       testID: 'TC-61808327,TC-61808328' do
      stub_fetch_mappings([
        mapping_row(template_api_name: 'onboarding_template', mapping_type: 'static', position: 1)
      ])

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      rows = export_hash[:checklist_template_mappings]

      expect(rows).to be_an(Array).and have_attributes(length: 1)
      expect(rows.first).to include(
        checklist_template_api_name: 'onboarding_template',
        mapping_type: 'static',
        position: 1,
        checklistable_type: 'catalog_item'
      )
    end
  end

  describe 'syncs mappings to task-service when catalog item is imported' do
    let(:module_handler) { InstanceManagement::Modules::CatalogItemConfiguration.new }
    let(:service_call_args) { { built_with: nil, called: false } }

    before do
      stub_fetch_mappings([])
      allow(TaskManagement::Service).to receive(:new) do |**kwargs|
        service_call_args[:built_with] = kwargs
        fake = double('TaskManagement::Service instance')
        allow(fake).to receive(:call) do
          service_call_args[:called] = true
          instance_double('ServiceResult', success?: true, error_message: nil)
        end
        fake
      end
    end

    it 'resolves template api_name -> template_id via InstanceConfiguration and POSTs the bulk-create payload',
       testID: 'TC-61808327,TC-61808328' do
      embedded_mappings = [
        {
          'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'static',
          'position' => 1
        }
      ]

      module_handler.safe_send(
        :apply_embedded_checklist_template_mappings_import!, catalog_item, embedded_mappings
      )

      expect(service_call_args[:called]).to be(true)
      kwargs = service_call_args[:built_with]
      expect(kwargs[:action]).to eq(:checklist_template_mappings)
      expect(kwargs[:workspace_id]).to eq(catalog_item.workspace_id)
      expect(kwargs[:checklist_template_mappings].first).to include(
        'checklist_template_id' => 'CLT-1',
        'checklistable_type' => 'catalog_item',
        'checklistable_id' => catalog_item.id,
        'mapping_type' => 'static',
        'position' => 1
      )
    end
  end

  # Asserts on the bulk payload (the importer's contract). Applying the
  # payload is task-service's responsibility and has its own coverage.
  describe 'Service catalog sync — bulk payload to task-service' do
    let(:module_handler)  { InstanceManagement::Modules::CatalogItemConfiguration.new }
    let(:target_existing) { [] }
    let(:posted_ops)      { [] }

    before do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings) do
        { 'checklist_template_mappings' => target_existing }
      end

      allow(TaskManagement::Service).to receive(:new) do |action:, **kwargs|
        posted_ops.replace(kwargs[:checklist_template_mappings] || []) if action == :checklist_template_mappings
        double('TaskManagement::Service', success?: true, error_message: nil).tap do |svc|
          allow(svc).to receive(:call).and_return(svc)
        end
      end
    end

    # is_empty short-circuits the condition resolver — no im_ref plumbing needed.
    def dynamic_conditions(field_name: 'department')
      { 'all' => [{ 'evaluate_on' => 'requester', 'name' => field_name,
                    'operator' => 'is_empty', 'value' => nil }] }
    end

    def sync_source_to_target(source_embedded_mappings)
      module_handler.safe_send(
        :apply_embedded_checklist_template_mappings_import!,
        catalog_item, source_embedded_mappings
      )
    end

    def existing_target_row(checklist_template_id:, mapping_type:, id: 'CLTM-1', conditions: nil)
      row = {
        'id' => id,
        'checklist_template_id' => checklist_template_id,
        'checklistable_type' => 'catalog_item',
        'checklistable_id' => catalog_item.id,
        'mapping_type' => mapping_type
      }
      row['conditions'] = conditions if conditions
      row
    end

    it 'static mapping: posts a single create with mapping_type=static',
       testID: 'TC-61824225' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'static', 'position' => 1 }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include(
        'checklist_template_id' => 'CLT-1',
        'checklistable_type' => 'catalog_item',
        'checklistable_id' => catalog_item.id,
        'mapping_type' => 'static',
        'position' => 1
      )
      expect(posted_ops.first).not_to have_key('_destroy')
    end

    it 'dynamic mapping: posts a single create with mapping_type=dynamic and conditions',
       testID: 'TC-61824226' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => dynamic_conditions }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include(
        'checklist_template_id' => 'CLT-1',
        'mapping_type' => 'dynamic'
      )
      expect(posted_ops.first['conditions']).to eq(dynamic_conditions)
    end

    it 'dynamic mapping condition update: re-posts the same template with new conditions and no destroy',
       testID: 'TC-61824227' do
      target_existing << existing_target_row(
        checklist_template_id: 'CLT-1', mapping_type: 'dynamic',
        conditions: { 'all' => [] }
      )

      updated = dynamic_conditions(field_name: 'location_id')
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1, 'conditions' => updated }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.none? { |op| op['_destroy'] }).to be(true)
      expect(posted_ops.first['conditions']).to eq(updated)
    end

    it 'dynamic mapping delete: posts a _destroy when the template is absent from the payload',
       testID: 'TC-61824228' do
      target_existing << existing_target_row(
        id: 'CLTM-7', checklist_template_id: 'CLT-1', mapping_type: 'dynamic'
      )

      sync_source_to_target([])

      expect(posted_ops).to eq([
        { 'id' => 'CLTM-7', '_destroy' => true, 'checklistable_type' => 'catalog_item' }
      ])
    end

    it 'static -> dynamic: re-posts the template with mapping_type=dynamic and no destroy',
       testID: 'TC-61824229' do
      target_existing << existing_target_row(checklist_template_id: 'CLT-1', mapping_type: 'static')

      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => dynamic_conditions }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.none? { |op| op['_destroy'] }).to be(true)
      expect(posted_ops.first).to include(
        'checklist_template_id' => 'CLT-1',
        'mapping_type' => 'dynamic'
      )
    end

    it 'dynamic -> static: re-posts the template with mapping_type=static and no destroy',
       testID: 'TC-61824230' do
      target_existing << existing_target_row(
        checklist_template_id: 'CLT-1', mapping_type: 'dynamic',
        conditions: { 'all' => [] }
      )

      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'static', 'position' => 1 }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.none? { |op| op['_destroy'] }).to be(true)
      expect(posted_ops.first).to include(
        'checklist_template_id' => 'CLT-1',
        'mapping_type' => 'static'
      )
    end

    it 'removing static and dynamic mappings: posts a _destroy for each existing target row',
       testID: 'TC-61824231' do
      target_existing.concat([
        existing_target_row(id: 'CLTM-1', checklist_template_id: 'CLT-1', mapping_type: 'static'),
        existing_target_row(id: 'CLTM-2', checklist_template_id: 'CLT-2', mapping_type: 'dynamic')
      ])

      sync_source_to_target([])

      expect(posted_ops).to contain_exactly(
        { 'id' => 'CLTM-1', '_destroy' => true, 'checklistable_type' => 'catalog_item' },
        { 'id' => 'CLTM-2', '_destroy' => true, 'checklistable_type' => 'catalog_item' }
      )
    end

    it 'deleting only the static mapping (when both static + dynamic exist on target) is synced',
       testID: 'TC-61824252' do
      target_existing.concat([
        existing_target_row(id: 'CLTM-S', checklist_template_id: 'CLT-2', mapping_type: 'static'),
        existing_target_row(id: 'CLTM-D', checklist_template_id: 'CLT-1', mapping_type: 'dynamic',
          conditions: { 'all' => [] })
      ])

      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1, 'conditions' => dynamic_conditions }
      ])

      expect(posted_ops.length).to eq(2)
      expect(posted_ops.first).to include(
        'checklist_template_id' => 'CLT-1', 'mapping_type' => 'dynamic'
      )
      expect(posted_ops.last).to eq(
        'id' => 'CLTM-S', '_destroy' => true, 'checklistable_type' => 'catalog_item'
      )
    end

    it 'reordering of dynamic mappings is synced via payload-declared positions',
       testID: 'TC-61824253,TC-61824246' do
      template_b_config = FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: 'CLT-2',
        entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        entity_api_name: 'security_template',
        module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
        title: 'Security template',
        workspace_api_name: Workspace.current.api_name
      )
      expect(template_b_config).to be_persisted

      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 2, 'conditions' => dynamic_conditions },
        { 'checklist_template_api_name' => 'security_template',
          'mapping_type' => 'dynamic', 'position' => 1, 'conditions' => dynamic_conditions }
      ])

      ordered = posted_ops.sort_by { |op| op['position'] }
      expect(ordered.map { |op| [op['checklist_template_id'], op['position']] }).to eq(
        [['CLT-2', 1], ['CLT-1', 2]]
      )
    end

    it 'match_type=ALL (AND) with mixed field types is synced and preserved',
       testID: 'TC-61824244' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => {
            'all' => [
              { 'evaluate_on' => 'requester', 'name' => 'department',
                'operator' => 'is_empty', 'value' => nil },
              { 'evaluate_on' => 'requester', 'name' => 'location_id',
                'operator' => 'is_empty', 'value' => nil }
            ]
          } }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first.dig('conditions', 'all').length).to eq(2)
      expect(posted_ops.first.dig('conditions')).not_to have_key('any')
    end

    it 'match_type=ANY (OR) with mixed field types is synced and preserved',
       testID: 'TC-61824245' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => {
            'any' => [
              { 'evaluate_on' => 'requester', 'name' => 'department',
                'operator' => 'is_empty', 'value' => nil },
              { 'evaluate_on' => 'requester', 'name' => 'reporting_manager',
                'operator' => 'is_empty', 'value' => nil }
            ]
          } }
      ])

      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first.dig('conditions', 'any').length).to eq(2)
      expect(posted_ops.first.dig('conditions')).not_to have_key('all')
    end

    it 'requester user-field rule (first_name + email) is synced verbatim (no im_ref required)',
       testID: 'TC-61824241' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => {
            'all' => [
              { 'evaluate_on' => 'requester', 'name' => 'first_name',
                'operator' => 'is', 'value' => 'Asir' },
              { 'evaluate_on' => 'requester', 'name' => 'email',
                'operator' => 'is', 'value' => 'asir@example.com' }
            ]
          } }
      ])

      rules = posted_ops.first.dig('conditions', 'all')
      expect(rules.map { |r| [r['name'], r['value']] }).to eq(
        [['first_name', 'Asir'], ['email', 'asir@example.com']]
      )
    end

    it 'agent field rule (reporting_manager via requester evaluate_on) is synced',
       testID: 'TC-61824243' do
      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => {
            'all' => [
              { 'evaluate_on' => 'requester', 'name' => 'reporting_manager',
                'operator' => 'is_empty', 'value' => nil }
            ]
          } }
      ])

      rule = posted_ops.first.dig('conditions', 'all', 0)
      expect(rule['name']).to eq('reporting_manager')
      expect(rule['operator']).to eq('is_empty')
    end

    it 'custom user field rule resolves by name (not source id)',
       testID: 'TC-61824242' do
      cf = double('ContactField', id: 4242, name: 'cf_date02')
      allow(Account.current).to receive(:all_contact_fields).and_return(double('relation').tap { |r|
        allow(r).to receive(:index_by).and_return(4242 => cf)
      })

      user_field_config = FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: 4242,
        entity_type: 'ContactField',
        entity_api_name: 'joining_date',
        module_type: 'UserFieldConfiguration',
        title: 'Joining Date',
        workspace_api_name: Workspace.current.api_name
      )
      expect(user_field_config).to be_persisted

      sync_source_to_target([
        { 'checklist_template_api_name' => 'onboarding_template',
          'mapping_type' => 'dynamic', 'position' => 1,
          'conditions' => {
            'all' => [
              { 'evaluate_on' => 'requester', 'name' => 'joining_date',
                'operator' => 'is', 'value' => '2026-04-24', 'field_type' => 'date' }
            ]
          } }
      ])

      rule = posted_ops.first.dig('conditions', 'all', 0)
      expect(rule['name']).to eq('cf_date02')
      expect(rule['value']).to eq('2026-04-24')
    end

    it 'a template referenced by multiple catalog items propagates the resolved id to each',
       testID: 'TC-61824254' do
      second_item = create_service_item(category.id, workspace_id: Workspace.current.display_id)
      FactoryBot.create(
        :instance_configuration,
        account_id: Account.current.id,
        entity_id: second_item.id,
        entity_type: 'Catalog::Item',
        entity_api_name: second_item.api_name,
        module_type: 'CatalogItemConfiguration',
        title: second_item.name,
        workspace_api_name: Workspace.current.api_name
      )

      module_handler.safe_send(
        :apply_embedded_checklist_template_mappings_import!, catalog_item,
        [{ 'checklist_template_api_name' => 'onboarding_template', 'mapping_type' => 'static', 'position' => 1 }]
      )
      first_bulk = posted_ops.dup

      module_handler.safe_send(
        :apply_embedded_checklist_template_mappings_import!, second_item,
        [{ 'checklist_template_api_name' => 'onboarding_template', 'mapping_type' => 'static', 'position' => 1 }]
      )
      second_bulk = posted_ops.dup

      expect(first_bulk.first['checklist_template_id']).to eq('CLT-1')
      expect(second_bulk.first['checklist_template_id']).to eq('CLT-1')
      expect(first_bulk.first['checklistable_id']).to eq(catalog_item.id)
      expect(second_bulk.first['checklistable_id']).to eq(second_item.id)
    end

    it 'bulk import of many mappings on a single catalog item posts them in one bulk POST',
       testID: 'TC-61824255' do
      template_configs = (2..51).map do |n|
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_id: "CLT-#{n}",
          entity_type: IM_CONST::CHECKLIST_TEMPLATE_ENTITY_TYPE,
          entity_api_name: "tpl_#{n}",
          module_type: IM_CONST::CHECKLIST_TEMPLATE_MODULE_CONFIG,
          title: "Template #{n}",
          workspace_api_name: Workspace.current.api_name
        )
      end
      expect(template_configs.length).to eq(50)

      embedded = (2..51).map.with_index do |n, idx|
        { 'checklist_template_api_name' => "tpl_#{n}",
          'mapping_type' => 'dynamic', 'position' => idx + 1,
          'conditions' => dynamic_conditions }
      end

      sync_source_to_target(embedded)

      expect(posted_ops.length).to eq(50)
      expect(posted_ops.map { |op| op['checklist_template_id'] }.uniq.length).to eq(50)
    end

    it 'sync rejects mapping when catalog item is at max mappings on target',
       testID: 'TC-61824239,TC-61824237,TC-61824238' do
      allow(TaskManagement::Service).to receive(:new) do |action:, **kwargs|
        posted_ops.replace(kwargs[:checklist_template_mappings] || []) if action == :checklist_template_mappings
        double('TaskManagement::Service').tap do |svc|
          allow(svc).to receive(:call).and_return(svc)
          allow(svc).to receive(:success?).and_return(false)
          allow(svc).to receive(:error_message).and_return(
            'Maximum of 5 dynamic mappings allowed per checklistable'
          )
        end
      end

      expect do
        sync_source_to_target([
          { 'checklist_template_api_name' => 'onboarding_template',
            'mapping_type' => 'dynamic', 'position' => 1, 'conditions' => dynamic_conditions }
        ])
      end.to raise_error(
        InstanceManagement::Exceptions::ImportValidationException,
        /task-service rejected sync.*Maximum of 5 dynamic mappings/
      )
    end

    it 'previously rejected sync succeeds after freeing space on target',
       testID: 'TC-61824240' do
      attempt = 0
      allow(TaskManagement::Service).to receive(:new) do |action:, **kwargs|
        attempt += 1
        posted_ops.replace(kwargs[:checklist_template_mappings] || []) if action == :checklist_template_mappings
        double('TaskManagement::Service').tap do |svc|
          allow(svc).to receive(:call).and_return(svc)
          if attempt == 1
            allow(svc).to receive(:success?).and_return(false)
            allow(svc).to receive(:error_message).and_return('Maximum of 5 dynamic mappings allowed per checklistable')
          else
            allow(svc).to receive(:success?).and_return(true)
            allow(svc).to receive(:error_message).and_return(nil)
          end
        end
      end

      payload = [{ 'checklist_template_api_name' => 'onboarding_template',
                   'mapping_type' => 'dynamic', 'position' => 1,
                   'conditions' => dynamic_conditions }]

      expect { sync_source_to_target(payload) }.to raise_error(
        InstanceManagement::Exceptions::ImportValidationException
      )
      expect { sync_source_to_target(payload) }.not_to raise_error
      expect(posted_ops.length).to eq(1)
      expect(posted_ops.first).to include('mapping_type' => 'dynamic')
    end
  end
end
