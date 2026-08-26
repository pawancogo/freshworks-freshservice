# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::ChangeFieldConfiguration, instance_management: true do

  include Itil::ChangeHelper
  include Itil::AdminHelper
  include Cmdb::CmdbTestHelper
  include GroupHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeFieldConfiguration', _partial_status: false, _dependencies: false, global: true}
  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeFieldConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should update dependency im_config' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    ticket_nf, ticket_nf_im_configuration = nil, nil
    Timecop.freeze(Time.zone.now - 1.day) do
      ticket_nf = create_custom_field('change', {field_type: 'nested_field', workspace_id: p_ws.display_id })
      ticket_nf_im_configuration = Account.current.instance_configurations.find_by(entity_id: ticket_nf.id, entity_type: ticket_nf.class.name)
    end
    sub_picklist_value = ticket_nf.reload.picklist_values.first.sub_picklist_values.new(value: Faker::Lorem.characters(number: 10))
    sub_picklist_value.save!
    expect(ticket_nf_im_configuration.updated_at != ticket_nf_im_configuration.reload.updated_at).to be_truthy
  end

  it 'should find status config by api_name' do
    @account = Account.current
    module_handler = InstanceManagement::Modules::ChangeFieldConfiguration.new
    module_handler.safe_send(:resolve, 'ItilSharedPicklistConfiguration', 'black_out')
    module_handler.safe_send(:resolve, 'ChangeFieldConfiguration', 'black_out')
    value = module_handler.find_child_config_by_api_name(:ChangeFieldStatusConfiguration, :random, Workspace.current)
    expect(value).to be_nil
  end

  it 'Should import the picklist choices for an updated dropdown field' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current
    change_dp = create_custom_field('change', { name: 'custom_change_dropdown_1' })
    Account.current.instance_configurations.find_by(entity_id: change_dp.id, entity_type: change_dp.class.name)
    model_hash = described_class.new.export(change_dp.reload)
    model_hash[:picklist_values_attributes].push({value: 'TestChoice2'})
    described_class.new.import(change_dp, change_dp.api_name, model_hash)
  end

  it 'Should return whitelisted choices for change field' do
    @account = Account.current
    status_field = Account.current.change_fields.find_by(field_type: 'default_status')
    choice2 = status_field.itil_statuses.new(name: "TestChoice2", deleted: true)
    choice2.save!
    choice3 = status_field.itil_statuses.new(name: "TestChoice3")
    choice3.save!
    pk_data = Itil::StatusBlueprint.render_as_hash(choice3, view: :config_export)
    obj = InstanceManagement::Modules::Utils::ChangeFieldImporter.new({ model_hash: {}, instance_configuration: described_class.new, custom_field: nil })
    expect(obj.safe_send(:picklist_attributes, choice3, pk_data)).to eq({name: choice3.name, sla_timer: "on"})
    pk_data_deleted = Itil::StatusBlueprint.render_as_hash(choice2, view: :config_export)
    expect(obj.safe_send(:picklist_attributes, choice2, pk_data_deleted)).to eq({name: choice2.name, sla_timer: "on", deleted: true})
  ensure
    choice2&.destroy
    choice3&.destroy
  end

  it 'Should create instance configuration for the picklist values in dropdown field' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current

    change_dp = create_custom_field('change', { name: "#{Faker::Lorem.word}_1" })
    change_dp.reload

    described_class.new.safe_send(:populate_all_configuration)

    expect(Account.current.instance_configurations.where(entity_id: change_dp.picklist_values.ids).count > 0).to eq(true)

    change_ct = create_custom_field('change', {field_type: 'custom_text' })
    change_ct.reload

    described_class.new.populate_picklist_configuration(change_ct, change_ct.picklist_values)
    expect(Account.current.instance_configurations.where(entity_id: change_ct.picklist_values.ids).count == 0).to eq(true)

    change_dp.destroy
    change_ct.destroy
  end

  it 'Should create instance configuration for the verify_all_configurations' do
    @account = Account.current
    p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
    p_ws.make_current

    change_dp = create_custom_field('change', { name: "#{Faker::Lorem.word}_1" })
    change_dp.reload

    described_class.new.safe_send(:populate_all_configuration)
    described_class.new.safe_send(:verify_all_configurations)

    expect(Account.current.instance_configurations.where(entity_id: change_dp.picklist_values.ids).count > 0).to eq(true)

    change_dp.destroy
  end

  let(:configuration) { described_class.new }
  let(:workspace) { Workspace.current }
  let(:account) { Account.current }

  describe '#find_child_config_by_api_name' do
    context 'when child_module_type is unknown' do
      it 'returns nil for unknown module type' do
        result = configuration.find_child_config_by_api_name(:UnknownType, 'test_api_name', workspace)
        expect(result).to be_nil
      end
    end
  end

  describe '#set_target_workspace' do
    let(:operation_context) { InstanceManagement::ConfigSet.operation_contexts[:workspace_migration] }
    let(:model_hash) do
      {
        workspace_api_name: 'old_workspace',
        ws_field_mappings: [
          { workspace_api_name: 'old_workspace' }
        ]
      }
    end

    context 'when operation_context is workspace_migration' do
      it 'updates workspace_api_name in model_hash' do
        configuration.set_target_workspace(model_hash, operation_context)
        expect(model_hash[:workspace_api_name]).to eq(Workspace.current.api_name)
      end

      it 'updates workspace_api_name in ws_field_mappings' do
        configuration.set_target_workspace(model_hash, operation_context)
        expect(model_hash[:ws_field_mappings].first[:workspace_api_name]).to eq(Workspace.current.api_name)
      end
    end

    context 'when operation_context is not workspace_migration' do
      let(:other_context) { 'other_context' }

      it 'does not modify the model_hash' do
        original_hash = model_hash.deep_dup
        configuration.set_target_workspace(model_hash, other_context)
        expect(model_hash).to eq(original_hash)
      end
    end

    context 'when ws_field_mappings is nil' do
      let(:model_hash_without_mappings) { { workspace_api_name: 'old_workspace' } }

      it 'only updates workspace_api_name' do
        configuration.set_target_workspace(model_hash_without_mappings, operation_context)
        expect(model_hash_without_mappings[:workspace_api_name]).to eq(Workspace.current.api_name)
      end
    end
  end

  describe '#construct_hyperlink' do
    let(:model) { instance_double('Itil::ChangeField', workspace_id: 456) }

    it 'returns the correct URL format' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to eq('/ws/456/admin/form_fields/change#change_fields')
    end

    it 'includes the workspace_id in the URL' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to include(model.workspace_id.to_s)
    end

    it 'includes the correct module type in the URL' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to include('/form_fields/change')
    end

    it 'includes the correct anchor' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to end_with('#change_fields')
    end
  end

  describe '#fallback_url' do
    it 'returns the correct URL format' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to eq('/ws/456/admin/form_fields/change#change_fields')
    end

    it 'includes the provided workspace_id' do
      workspace_id = 789
      result = configuration.send(:fallback_url, workspace_id)
      expect(result).to include(workspace_id.to_s)
    end

    it 'includes the correct module type in the URL' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to include('/form_fields/change')
    end

    it 'includes the correct anchor' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to end_with('#change_fields')
    end

    it 'maintains consistent URL structure' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to start_with('/ws/')
      expect(result).to include('/admin/form_fields')
    end
  end

  private

  def successful_import_model
    create_custom_field('change', {field_type: 'custom_number', workspace_id: @source_workspace.display_id })
  end

  def expected_keys
    %i[label label_in_portal description field_type position required visible_in_portal editable_in_portal required_in_portal required_for_closure state default deleted field_options type name workspace_api_name ws_field_mappings api_name active]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    create_custom_field('change', {field_type: 'custom_number', workspace_id: @source_workspace.display_id })
  end

  def all_import_models
    @account = Account.current
    previous_fields = @source_workspace.change_fields
    create_change_fields(@source_workspace.display_id)
    @source_workspace.change_fields.reload
    @source_workspace.change_fields - previous_fields
  end

  def create_change_fields(workspace_id)
    create_custom_field('change', {field_type: 'custom_text', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_dropdown', workspace_id: workspace_id })
    create_change_date_field(workspace_id)
    create_change_multiselect_dropdown_field(workspace_id)
    create_change_lookup_field(workspace_id: workspace_id)
    create_change_multi_lookup_field(workspace_id: workspace_id)
    create_custom_field('change', {field_type: 'nested_field', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_paragraph', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_decimal', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_checkbox', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_number', workspace_id: workspace_id })
  end

  def model_dependency_list
    ['Itil::Department', 'Cmdb::Location', 'Group']
  end

  def new_model_data_with_dependency
    department = create_department
    location = create_location
    agent_group = create_group(Account.current)
    conditions = [{'name' => 'department_id', 'operator' => 'is', 'value' => department.id, 'display_name' => department.name }, {'name' => 'location_id', 'operator' => 'is', 'value' => location.id }, {'name' => 'agent_group_id', 'operator' => 'is', 'value' => agent_group.id }]
    create_change_multi_lookup_field({ data_source: 2, conditions: conditions })
  end

  def model_for_api_name(label = Faker::Name.name)
    create_custom_field('change', { account_id: Account.current.id, label: label, field_type: 'custom_dropdown', workspace_id: Workspace.current.display_id, picklist_values_attributes: [{value: Faker::Name.name}] })
  end

  def model_scoper
    Account.current.change_fields.where(workspace_id: Workspace.current.display_id)
  end

  def api_name_attribute
    :label
  end

  def max_name_length
    50
  end
end
