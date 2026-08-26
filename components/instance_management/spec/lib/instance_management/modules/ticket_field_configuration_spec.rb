# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::TicketFieldConfiguration, instance_management: true do

  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include ContactFieldsHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'TicketFieldConfiguration', _partial_status: false, _dependencies: false, global: true}
  it_should_behave_like :ConfigurationActions, {module_name: 'TicketFieldConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    @agent.make_current
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it 'should update dependency im_config' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    ticket_dp, ticket_dp_im_configuration = nil, nil
    Timecop.freeze(Time.zone.now - 1.day) do
      ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp_im_configuration = Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
    end
    picklist_value = ticket_dp.reload.picklist_values.new(value: Faker::Lorem.characters(number: 10))
    picklist_value.save!
    expect(ticket_dp_im_configuration.updated_at != ticket_dp_im_configuration.reload.updated_at).to be_truthy
  end

  it 'Should import the picklist choices for an updated dropdown field' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(2) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
    Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
    model_hash = described_class.new.export(ticket_dp.reload)
    model_hash[:picklist_values_attributes].push({value: 'TestChoice2'})
    described_class.new.import(ticket_dp, ticket_dp.api_name, model_hash)
  end

  it 'Should import the picklist choices for an updated ticket status field' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    status_field = Account.current.ticket_fields_only.find_by(field_type: 'default_status')
    status_field.ticket_statuses.first.update(deleted: true)
    Account.current.instance_configurations.find_by(entity_id: status_field.id, entity_type: status_field.class.name)
    model_hash = described_class.new.export(status_field.reload)
    model_hash[:ticket_statuses_attributes].push({name: 'TestChoice2', customer_display_name: 'TestChoice2', stop_sla_timer: false})
    described_class.new.import(status_field, status_field.api_name, model_hash)
    status_field.ticket_statuses.first.update(deleted: false)
  end

  it 'Should import new source choice for source field' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    source_field = Account.current.ticket_fields_only.find_by(field_type: 'default_source')
    model_hash = described_class.new.export(source_field.reload)
    source_name = Faker::Lorem.word
    model_hash[:choices].push({visible: true, default: nil, api_name: source_name, position: 1, field_type: 1, name: source_name })
    described_class.new.import(source_field, source_field.api_name, model_hash)
    expect(Helpdesk::TicketSource.find_by(api_name: source_name).position).to_not eq(1)
  end

  it 'Should validate section field in active workspaces' do
    @account = Account.current
    field = create_section_field({ workspace_id: Workspace.primary_workspace_display_id })
    section = field.sections.first
    Ticket::SectionBlueprint.render_as_hash(section, view: :config_export)

    allow_any_instance_of(Workspace).to receive(:draft_or_active?).and_return(false)
    Ticket::SectionBlueprint.render_as_hash(section, view: :config_export)

    allow_any_instance_of(Helpdesk::TicketField).to receive(:workspace).and_return(nil)
    Ticket::SectionBlueprint.render_as_hash(section, view: :config_export)

    allow_any_instance_of(Helpdesk::SectionField).to receive(:base_field).and_return(nil)
    Ticket::SectionBlueprint.render_as_hash(section, view: :config_export)
  end

  it 'should delete section fields after post import changes' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(2) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
    ticket_dp.field_options = { 'section' => true, 'meta' => { 'visible_in_approvals_page' => false, 'section_present' => false }}
    ticket_dp.save(validate: false)
    described_class.new.post_import_changes
  end

  it 'should set status for custom object lookup field as partially completed if \
    the referred custom object was not found on ticket field create' do

    model_hash = {label: 'co-lookup-field', label_in_portal: 'co-lookup-field', description: '', field_type: 'custom_lookup',
                  position: 19, required: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false,
                  required_for_closure: false, state: 1, default: false, deleted: false, api_name: 'co-lookup-field',
                  field_options: {'data_source' => 'bo_99999999999999', 'conditions' => [], 'meta' => {'visible_in_approvals_page' => false}, 'bo_id' => 99999999999999,
                                  'bo_api_name' => 'co-lookup-field'}, type: 'lookup', name: 'lf_one', workspace_api_name: 'it:it',
                  ws_field_mappings: [{position: 15, workspace_api_name: 'it:it'}]}

    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

    instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
    instance_configuration.operation_context = 0
    instance_configuration.source_account_id = @account.id
    instance_configuration.source_workspace = pws

    ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
    allow_any_instance_of(Helpdesk::TicketFieldService).to receive(:create_field).and_return(ticket_field)

    test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, nil)
    status, _ = test_instance.create_ticket_field

    expect(status).to be_eql(:partially_completed)
  end

  it 'should set status for custom object lookup field as partially completed if \
    the referred custom object was not found on ticket field update' do

    model_hash = {label: 'co-lookup-field', label_in_portal: 'co-lookup-field', description: '', field_type: 'custom_lookup',
                  position: 19, required: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false,
                  required_for_closure: false, state: 1, default: false, deleted: false, api_name: 'co-lookup-field',
                  field_options: {'data_source' => 'bo_99999999999999', 'conditions' => [], 'meta' => {'visible_in_approvals_page' => false}, 'bo_id' => 99999999999999,
                                  'bo_api_name' => 'co-lookup-field'}, type: 'lookup', name: 'lf_one', workspace_api_name: 'it:it',
                  ws_field_mappings: [{position: 15, workspace_api_name: 'it:it'}]}

    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

    instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
    instance_configuration.operation_context = 0
    instance_configuration.source_account_id = @account.id
    instance_configuration.source_workspace = pws

    ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
    allow(ticket_field).to receive(:update!).and_return(true)

    test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, ticket_field)
    status, _ = test_instance.update_field

    expect(status).to be_eql(:partially_completed)
  end

  it 'should set status for custom object lookup field as validation failed if \
    the referred custom object was found on ticket field update but the update failed' do

    model_hash = {label: 'co-lookup-field', label_in_portal: 'co-lookup-field', description: '', field_type: 'custom_lookup',
                  position: 19, required: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false,
                  required_for_closure: false, state: 1, default: false, deleted: false, api_name: 'co-lookup-field',
                  field_options: {'data_source' => 'bo_99999999999999', 'conditions' => [], 'meta' => {'visible_in_approvals_page' => false}, 'bo_id' => 99999999999999,
                                  'bo_api_name' => 'co-lookup-field'}, type: 'lookup', name: 'lf_one', workspace_api_name: 'it:it',
                  ws_field_mappings: [{position: 15, workspace_api_name: 'it:it'}]}

    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

    instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
    instance_configuration.operation_context = 0
    instance_configuration.source_account_id = @account.id
    instance_configuration.source_workspace = pws

    ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
    allow(ticket_field).to receive(:update!).and_return(false)
    allow(instance_configuration).to receive(:resolve).and_return(88888888888888)

    test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, ticket_field)
    status, _ = test_instance.update_field

    expect(test_instance.instance_variable_get('@partially_completed')).to be_eql(false)
    expect(status).to be_eql(:validation_failed)
  end

  it 'should process section fields data' do
    @account = Account.current

    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
    instance_configuration.operation_context = 0
    instance_configuration.source_account_id = @account.id
    instance_configuration.source_workspace = pws
    field = create_section_field({ workspace_id: Workspace.primary_workspace_display_id })
    section = field.sections.first
    model_hash = Ticket::TicketFieldBlueprint.render_as_hash(field, view: :config_export)

    test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, field)
    test_instance.safe_send(:process_ticket_sections, field, model_hash[:sections])

    allow_any_instance_of(InstanceManagement::Modules::Utils::TicketFieldImporter).to receive(:fetch_current_base_fields).and_return({})
    test_instance.safe_send(:process_section_fields, section, [], [])

    test_instance.safe_send(:clear_section_fields, section, [12, 13])
  end

  describe 'when importing custom object lookup field' do

    let(:model_hash) do
      {
        label: 'co-lookup-field',
        label_in_portal: 'co-lookup-field',
        description: '',
        field_type: 'custom_lookup',
        position: 19,
        required: false,
        visible_in_portal: true,
        editable_in_portal: true,
        required_in_portal: false,
        required_for_closure: false,
        state: 1,
        default: false,
        deleted: false,
        api_name: 'co-lookup-field',
        field_options: {'data_source' => 'bo_99999999999999', 'conditions' => [], 'meta' => {'visible_in_approvals_page' => false}, 'bo_id' => 99999999999999, 'bo_api_name' => 'co-lookup-field'}, type: 'lookup', name: 'lf_one', workspace_api_name: 'it:it', ws_field_mappings: [{position: 15, workspace_api_name: 'it:it'}]
      }
    end

    it 'should set status for custom object lookup field as partially completed when referred custom object not found but contact_field is found' do
      contact_field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      model_hash[:field_options]['conditions'] = [{ 'parent_value' => 'current_user', 'value' => contact_field.api_name}]
      pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

      instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
      instance_configuration.operation_context = 0
      instance_configuration.source_account_id = @account.id
      instance_configuration.source_workspace = pws

      ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
      allow_any_instance_of(Helpdesk::TicketFieldService).to receive(:create_field).and_return(ticket_field)

      test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, nil)
      status, _ = test_instance.create_ticket_field
      expect(status).to be_eql(:partially_completed)
    ensure
      contact_field&.destroy!
    end

    it 'should set status for custom object lookup field as partially completed when referred custom object and contact field not found' do
      contact_field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      model_hash[:field_options]['conditions'] = [{ 'parent_value' => 'current_user', 'value' => contact_field.api_name}]
      pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      contact_field&.destroy!

      instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
      instance_configuration.operation_context = 1
      instance_configuration.source_account_id = @account.id
      instance_configuration.source_workspace = pws

      ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
      allow_any_instance_of(Helpdesk::TicketFieldService).to receive(:create_field).and_return(ticket_field)

      test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, nil)
      status, _ = test_instance.create_ticket_field
      expect(status).to be_eql(:partially_completed)
    ensure
      contact_field&.destroy!
    end

    it 'should set status for custom object lookup field as completed when referred custom object lookup found' do
      contact_field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      bo = create_bo
      allow_any_instance_of(Itil::BusinessObject).to receive(:lego_entity).and_return(bo.lego_entity)
      model_hash[:field_options]['bo_id'] = bo.id
      model_hash[:field_options]['bo_api_name'] = bo.api_name
      allow_any_instance_of(Lego::LegoEntityField).to receive(:type).and_return(Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete])
      model_hash[:field_options]['conditions'] = [{ 'name' => "#{bo.lego_entity.fields.last.name}", 'value' => "null" }]
      pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      contact_field&.destroy!

      instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
      instance_configuration.operation_context = 1
      instance_configuration.source_account_id = @account.id
      instance_configuration.source_workspace = pws

      ticket_field = Account.current.ticket_fields.build(model_hash.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
      allow_any_instance_of(Helpdesk::TicketFieldService).to receive(:create_field).and_return(ticket_field)

      test_instance = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration, nil)
      status, _ = test_instance.create_ticket_field
      expect(status).to be_eql(:completed)
    ensure
      contact_field&.destroy!
    end
  end

  it 'should create ticket source with api_name' do
    ticket_field = Account.current.ticket_fields.find_by(field_type: 'default_source')
    source_name = Faker::Lorem.characters(number: 7)
    ticket_field.update_ticket_source([{visible: true, default: false, api_name: source_name, field_type: 1, name: source_name }])
    expect(ticket_field.choices.last[0]).to eq(source_name)
  end

  describe '#find_child_config_by_api_name' do
    let(:workspace) { Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id) }
    let(:configuration) { described_class.new }

    it 'returns picklist value for TicketPicklistConfiguration' do
      picklist = Helpdesk::PicklistValue.create!(account_id: Account.current.id, api_name: 'test_picklist', value: 'Test Value')
      result = configuration.find_child_config_by_api_name(:TicketPicklistConfiguration, 'test_picklist', workspace)
      expect(result).to eq('Test Value')
      picklist.destroy!
    end

    it 'returns status id for TicketStatusChoiceConfiguration' do
      api_name = 'test_status'
      status = double('status', api_name: api_name, status_id: 123)
      allow(workspace).to receive(:ticket_status_values_from_cache).and_return([status])

      result = configuration.find_child_config_by_api_name(:TicketStatusChoiceConfiguration, api_name, workspace)
      expect(result).to eq(123)
    end

    it 'returns choice id for TicketSourceChoiceConfiguration' do
      api_name = 'test_source'
      source = double('source', api_name: api_name, choice_id: 456)
      allow(workspace).to receive(:ticket_sources_from_cache).and_return([source])

      result = configuration.find_child_config_by_api_name(:TicketSourceChoiceConfiguration, api_name, workspace)
      expect(result).to eq(456)
    end

    it 'returns nil for unknown child module type' do
      result = configuration.find_child_config_by_api_name(:UnknownType, 'test', workspace)
      expect(result).to be_nil
    end
  end

  describe '#set_target_workspace' do
    let(:configuration) { described_class.new }
    let(:workspace) { Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id) }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(workspace).to receive(:api_name).and_return('test_workspace')
    end

    it 'does not modify model hash when operation context is not workspace migration' do
      model_hash = { workspace_api_name: 'old_workspace' }
      configuration.set_target_workspace(model_hash, 'other_context')
      expect(model_hash[:workspace_api_name]).to eq('old_workspace')
    end

    it 'updates workspace api names when operation context is workspace migration' do
      model_hash = {
        workspace_api_name: 'old_workspace',
        ws_field_mappings: [{ workspace_api_name: 'old_workspace' }],
        sections: [{
          section_fields: [{
            base_field: {
              workspace_api_name: 'old_workspace',
              ws_field_mappings: [{ workspace_api_name: 'old_workspace' }]
            }
          }]
        }]
      }

      configuration.set_target_workspace(model_hash, InstanceManagement::ConfigSet.operation_contexts[:workspace_migration])

      expect(model_hash[:workspace_api_name]).to eq('test_workspace')
      expect(model_hash[:ws_field_mappings].first[:workspace_api_name]).to eq('test_workspace')
      expect(model_hash[:sections].first[:section_fields].first[:base_field][:workspace_api_name]).to eq('test_workspace')
      expect(model_hash[:sections].first[:section_fields].first[:base_field][:ws_field_mappings].first[:workspace_api_name]).to eq('test_workspace')
    end
  end

  describe '#construct_hyperlink' do
    let(:configuration) { described_class.new }
    let(:model) { double('model', workspace_id: 123) }

    it 'returns the correct hyperlink format' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to eq('/ws/123/admin/form_fields/ticket#ticket_fields')
    end
  end

  describe '#fallback_url' do
    let(:configuration) { described_class.new }

    it 'returns the correct fallback url format' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to eq('/ws/456/admin/form_fields/ticket#ticket_fields')
    end
  end

  private

  def successful_import_model
    create_lookup_field(@source_workspace.display_id)
  end

  def expected_keys
    %i[label label_in_portal description field_type position required visible_in_portal editable_in_portal required_in_portal required_for_closure state default deleted field_options type name workspace_api_name ws_field_mappings api_name]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    create_lookup_field(@source_workspace.display_id)
  end

  def all_import_models
    @account = Account.current
    previous_fields = Account.current.ticket_fields
    create_ticket_fields(@source_workspace.display_id)
    Account.current.ticket_fields.reload
    Account.current.ticket_fields - previous_fields
  end

  def create_ticket_fields(workspace_id)
    create_custom_field_ticket(random_ticket_field_label(30), :text, { workspace_id: @source_workspace.display_id })
    create_custom_field(Faker::Lorem.characters(number: 7), 'date', { date_only: true, workspace_id: workspace_id })
    create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(5) { Faker::Lorem.characters(number: 7) }, true, workspace_id)
    create_multiselect_dropdown_field(Array.new(5) { Faker::Lorem.characters(number: 7) }, workspace_id)
    create_lookup_field(workspace_id)
    create_multi_lookup_field(workspace_id)
    create_section_field({ workspace_id: @source_workspace.display_id })
    options = {field_choices: nested_field_options}
    create_dependent_custom_field(Array.new(3) { Faker::Lorem.characters(number: 7) }, options, workspace_id)
  end

  def nested_field_options
    [
      { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
          { 'label' => 'New South Wales',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
          { 'label' => 'Queensland',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
      ] },
      { 'label' => 'USA', 'position' => '0', 'nested_options' => [
          { 'label' => 'California',
            'position' => '0',
            'nested_options' =>
            [
              { 'label' => 'Burlingame', 'position' => '0' },
              { 'label' => 'Los Angeles', 'position' => '0' },
          ] },
          { 'label' => 'Texas',
            'position' => '0',
            'nested_options' =>
            [
              { 'label' => 'Houston', 'position' => '0' },
              { 'label' => 'Dallas', 'position' => '0' }
          ] }
      ] }
    ]
  end

  def model_dependency_list
    ['Itil::Department', 'Cmdb::Location', 'Group']
  end

  def new_model_data_with_dependency
    department = create_department
    location = create_location
    agent_group = create_group(Account.current)
    conditions = [{'name' => 'department_id', 'operator' => 'is', 'value' => department.id, 'display_name' => department.name }, {'name' => 'location_id', 'operator' => 'is', 'value' => location.id }, {'name' => 'agent_group_id', 'operator' => 'is', 'value' => agent_group.id }]
    create_multi_lookup_field(nil, { data_source: 2, condition: conditions, account: Account.current })
  end

  def model_for_api_name(label = Faker::Name.name)
    create_multi_lookup_field(Workspace.current.display_id, {field_alias: label, data_source: 2, account: Account.current })
  end

  def api_name_attribute
    :label
  end

  def model_scoper
    Account.current.ticket_fields.where(workspace_id: Workspace.current.display_id)
  end

  def max_name_length
    50
  end

  def create_bo
    @source_account.make_current
    bo_params = {
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    }
    bo = Account.current.business_objects.new(bo_params)

    field_types = %i(text data date_time paragraph auto_complete number)
    lego_entity = LegoEntityFaker.lego_entity(field_types)
    lego_fields = [LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:requester],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'lego_related_object_type' => 'NATIVE',
      'related_entity_id' => Itil::BusinessObject::BoConstants::LOOKUP_LEGO_ID_BY_ID[1],
      'field_id' => Faker::Number.number(digits: 2)
    })]
    lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
    lego_entity.save
    bo.lego_entity_id = lego_entity.id
    bo.save
    bo.instance_variable_set('@lego_entity', lego_entity)
    bo
  end

  describe "ticket custom_dropdown - api_name" do
    it 'Should import the dropdown field api_name and choice api_name' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(2) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the dropdown field api_name and choice api_name - dump case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 7), Array.new(2) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.update(label: Faker::Lorem.characters(number: 7))
      Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the dropdown field api_name and choice api_name - trimming case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: max_name_length)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(2) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      expect(model_hash[:api_name]).to eq(field_name[0, max_name_length])
      expect(model_hash[:api_name]).to eq(ticket_dp.api_name)
      @account.make_current
    end
  end

  describe "ticket status_field - api_name" do
    it 'Should import the field api_name and choice api_name' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      status_field = Account.current.ticket_fields_only.find_by(field_type: 'default_status')
      Account.current.instance_configurations.find_by(entity_id: status_field.id, entity_type: status_field.class.name)
      model_hash = described_class.new.export(status_field.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      described_class.new.import(target_field, status_field.api_name, source_data)
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name]).reload
      target_model_hash = described_class.new.export(target_field.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the field api_name and choice api_name - dump case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      status_field = Account.current.ticket_fields_only.find_by(field_type: 'default_status')
      status_field.update(label: Faker::Lorem.characters(number: 7))
      Account.current.instance_configurations.find_by(entity_id: status_field.id, entity_type: status_field.class.name)
      model_hash = described_class.new.export(status_field.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      described_class.new.import(target_field, status_field.api_name, source_data)
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name]).reload
      target_model_hash = described_class.new.export(target_field.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the field api_name and choice api_name - trimming case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      status_field = Account.current.ticket_fields_only.find_by(field_type: 'default_status')
      field_name = Faker::Lorem.characters(number: max_name_length)
      status_field.update(label: field_name)
      Account.current.instance_configurations.find_by(entity_id: status_field.id, entity_type: status_field.class.name)
      model_hash = described_class.new.export(status_field.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      described_class.new.import(target_field, status_field.api_name, source_data)
      target_field = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name]).reload
      target_model_hash = described_class.new.export(target_field.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      expect(model_hash[:api_name]).to eq(status_field.api_name)
      @account.make_current
    end
  end

  describe "ticket custom_multi_dropdown - api_name" do
    it 'Should import the multi dropdown field api_name and choice api_name' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_msdp = create_multiselect_dropdown_field(field_alias: Faker::Lorem.characters(number: 7))
      Account.current.instance_configurations.find_by(entity_id: ticket_msdp.id, entity_type: ticket_msdp.class.name)
      model_hash = described_class.new.export(ticket_msdp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_msdp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the multi dropdown field api_name and choice api_name - dump case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_dp = create_multiselect_dropdown_field(field_alias: Faker::Lorem.characters(number: 7))
      ticket_dp.update(label: Faker::Lorem.characters(number: 7))
      Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the multi dropdown field api_name and choice api_name - trimming case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: max_name_length)
      ticket_dp = create_multiselect_dropdown_field(field_alias: field_name)
      Account.current.instance_configurations.find_by(entity_id: ticket_dp.id, entity_type: ticket_dp.class.name)
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      expect(model_hash[:api_name]).to eq("msf_#{field_name}"[0, max_name_length])
      expect(model_hash[:api_name]).to eq(ticket_dp.api_name)
      @account.make_current
    end
  end

  describe "ticket custom_lookup_field - api_name" do
    it 'Should import the lookup_field field api_name' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_lf = create_lookup_field(Workspace.current.display_id, LookupFields::Constants::DATA_SOURCES[4][0].to_s, {field_alias: Faker::Lorem.characters(number: 7)})
      Account.current.instance_configurations.find_by(entity_id: ticket_lf.id, entity_type: ticket_lf.class.name)
      model_hash = described_class.new.export(ticket_lf.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_lf.api_name, source_data)
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the lookup_field field api_name - dump case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      ticket_lf = create_lookup_field(Workspace.current.display_id, LookupFields::Constants::DATA_SOURCES[4][0].to_s, {field_alias: Faker::Lorem.characters(number: 7)})
      ticket_lf.update(label: Faker::Lorem.characters(number: 7))
      Account.current.instance_configurations.find_by(entity_id: ticket_lf.id, entity_type: ticket_lf.class.name)
      model_hash = described_class.new.export(ticket_lf.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_lf.api_name, source_data)
      target_lf = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_lf.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end

    it 'Should import the lookup_field field api_name - trimming case' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 55)
      ticket_lf = create_lookup_field(Workspace.current.display_id, LookupFields::Constants::DATA_SOURCES[4][0].to_s, {field_alias: field_name})
      Account.current.instance_configurations.find_by(entity_id: ticket_lf.id, entity_type: ticket_lf.class.name)
      model_hash = described_class.new.export(ticket_lf.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_lf.api_name, source_data)
      @target_account.clear_picklists_cache
      ticket_lf = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(ticket_lf.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    end
  end

  describe "Section Field cases" do

    it 'Should validate instance config population for section fields' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 30)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])

      described_class.new.populate_all_configuration

      expect(Account.current.instance_configurations.where(entity_id: ticket_dp.id).count > 0).to eq(true)

      ticket_dp.destroy
    end

    it 'Should move fields inside section out incase of delete the section' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 30)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache

      @account.make_current
      ticket_dp.sections.last.destroy

      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_ticket_dp = Helpdesk::TicketField.find_by(api_name: ticket_dp.api_name)
      described_class.new.import(target_ticket_dp, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    ensure
      ticket_dp.destroy
      target_ticket_dp.destroy
    end

    it 'Should move fields inside section out incase of delete the fields inside the section' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 20)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache

      @account.make_current
      ticket_dp.sections.last.section_fields.last.destroy

      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_ticket_dp = Helpdesk::TicketField.find_by(api_name: ticket_dp.api_name)
      allow_any_instance_of(InstanceManagement::Modules::Utils::TicketFieldImporter).to receive(:from_sync).and_return(true)
      described_class.new.import(target_ticket_dp, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    ensure
      ticket_dp.destroy
      target_ticket_dp.destroy
    end

    it 'Should throw an error when trying to add new section with an existing label' do
      @prev_account = Account.current
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 20)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      @account = Account.current
      dup_ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 20), Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      dup_ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [dup_ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [dup_ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])

      source_data = model_hash.deep_dup
      expect { described_class.new.import(nil, ticket_dp.api_name, source_data) }.to raise_exception(InstanceManagement::Exceptions::ImportValidationException)
      @prev_account.make_current
    ensure
      ticket_dp.destroy
    end

    it 'Should throw an error when trying to update label of existing section with existing label' do
      @prev_account = Account.current
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 20)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache
      @account = Account.current
      dup_ticket_dp = create_custom_field_dropdown(Faker::Lorem.characters(number: 20), Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      dup_ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section3', value_mapping: [dup_ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}])

      @prev_account.make_current
      ticket_dp.sections.last.update(label: 'section3')

      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      allow_any_instance_of(described_class).to receive(:from_sync?).and_return(true)
      expect { described_class.new.import(target_dp, ticket_dp.api_name, source_data) }.to raise_exception(InstanceManagement::Exceptions::ImportValidationException)
      @prev_account.make_current
    ensure
      ticket_dp.destroy
    end

    it 'Should import section field as parent field' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 20)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload
      create_section_fields(ticket_dp, [{title: 'section1', value_mapping: [ticket_dp.picklist_values.first.id], ticket_fields: %w[dropdown text]}, {title: 'section2', value_mapping: [ticket_dp.picklist_values.last.id], ticket_fields: %w[text paragraph]}])
      model_hash = described_class.new.export(ticket_dp.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, ticket_dp.api_name, source_data)
      @target_account.clear_picklists_cache

      @account.make_current
      sec_field = Helpdesk::TicketField.find_by(id: ticket_dp.sections.last.section_fields.first.base_field_id)

      model_hash = described_class.new.export(sec_field.reload)
      @target_account.make_current
      source_data = model_hash.deep_dup
      target_ticket_dp = Helpdesk::TicketField.find_by(api_name: sec_field.api_name)
      allow_any_instance_of(described_class).to receive(:from_sync?).and_return(true)
      described_class.new.import(target_ticket_dp, sec_field.api_name, source_data)
      @target_account.clear_picklists_cache
      target_dp = @target_account.ticket_fields.find_by(api_name: model_hash[:api_name])
      target_model_hash = described_class.new.export(target_dp.reload)
      expect(JsonCompare.get_diff(target_model_hash, model_hash)).to eq({})
      @account.make_current
    ensure
      ticket_dp.destroy
      target_ticket_dp.destroy
    end
  end

  it 'Should import status field new choice' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    p_ws.make_current
    status_field = Account.current.ticket_fields_only.find_by(field_type: 'default_status')
    model_hash = described_class.new.export(status_field.reload)
    status_name = Faker::Lorem.characters(number: 15)
    model_hash[:ticket_statuses_attributes].push({name: status_name, customer_display_name: status_name, stop_sla_timer: false})
    described_class.new.import(status_field, status_field.api_name, model_hash)
    expect(status_field.ticket_statuses.find_by(name: status_name)).not_to be(nil)
  end

  it 'Should import urgency field rename choices' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    p_ws.make_current
    urgency_field = Account.current.ticket_fields_only.find_by(field_type: 'default_urgency')
    model_hash = described_class.new.export(urgency_field.reload)
    model_hash[:field_options] = {agent_choices: [{option_id: 1, value: 'Low Updated'}, {option_id: 2, value: 'Medium Updated'}, {option_id: 3, value: 'High Updated'}], requester_choices: [{option_id: 1, value: 'Low Updated'}, {option_id: 2, value: 'Medium Updated'}, {option_id: 3, value: 'High Updated'}], 'meta' => {'visible_in_approvals_page' => false}}
    described_class.new.import(urgency_field, urgency_field.api_name, model_hash)
    expect(urgency_field.field_options[:agent_choices].first[:value]).to eq('Low Updated')
  end

  it 'Should return whitelisted choices for ticket field' do
    @account = Account.current
    status_field = Account.current.ticket_fields.find_by(field_type: 'default_status')
    choice2 = status_field.ticket_statuses.new(name: "TestChoice2", deleted: true)
    choice2.save!
    choice3 = status_field.ticket_statuses.new(name: "TestChoice3")
    choice3.save!
    pk_data = Ticket::TicketStatusBlueprint.render_as_hash(choice3, view: :config_export)
    obj = InstanceManagement::Modules::Utils::TicketFieldImporter.new({}, described_class.new, nil)
    expect(obj.safe_send(:picklist_attributes, choice3, pk_data)).not_to be(nil)
    pk_data = Ticket::TicketStatusBlueprint.render_as_hash(choice2, view: :config_export)
    expect(obj.safe_send(:picklist_attributes, choice2, pk_data)).not_to be(nil)
  ensure
    choice2&.destroy
    choice3&.destroy
  end
end
