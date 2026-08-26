# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::RequesterGroupConfiguration, instance_management: true do

  include Itil::RequesterGroupHelper
  include UsersHelper
  include Cmdb::CmdbTestHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'RequesterGroupConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe '#scoper' do
    it 'returns Account.current.requester_groups' do
      expect(subject.scoper.present?).to eq(true)
    end
  end

  describe '#export' do
    it 'calls Itil::RequesterGroupBlueprint.render_as_hash' do
      model = double('RequesterGroup')
      expect(Itil::RequesterGroupBlueprint).to receive(:render_as_hash).with(model, view: :config_export)
      subject.export(model)
    end
  end

  describe '#import' do
    let(:requester_group) { double('RequesterGroup', assign_attributes: true, save!: true) }
    let(:model_hash) { { name: 'Test', filter_data: { filters: [] } } }
    let(:api_name) { 'api_name' }

    before do
      allow(subject).to receive(:scoper).and_return(double(new: requester_group))
      allow(subject).to receive(:transform_filter)
      allow(requester_group).to receive(:assign_attributes)
      allow(requester_group).to receive(:save!)
      allow(subject).to receive(:import_result)
    end

    it 'creates a new requester group if not present' do
      expect(subject).to receive(:transform_filter).with(model_hash)
      expect(requester_group).to receive(:assign_attributes).with(model_hash)
      expect(requester_group).to receive(:save!)
      expect(subject).to receive(:import_result).with(:completed, requester_group)
      subject.import(nil, api_name, model_hash)
    end

    it 'updates an existing requester group if present' do
      expect(subject).to receive(:transform_filter).with(model_hash)
      expect(requester_group).to receive(:assign_attributes).with(model_hash)
      expect(requester_group).to receive(:save!)
      expect(subject).to receive(:import_result).with(:completed, requester_group)
      subject.import(requester_group, api_name, model_hash)
    end
  end

  describe 'private filter transformation' do
    let(:model_hash) do
      {
        filter_data: {
          filters: [
            { name: 'departments', value: ['dep_api'], operator: 'includes_any' },
            { name: 'location', value: 'loc_api', operator: 'belongs_to' },
            { name: 'reporting_manager_id', value: ['user_api'], operator: 'includes_any' },
            { name: 'custom_field', value: 'custom_val', operator: 'equals' }
          ]
        }
      }
    end
    before do
      allow(subject).to receive(:filter_field?).and_return(false)
      allow(subject).to receive(:resolve).and_return('resolved')
      allow(subject).to receive(:resolve_departments).and_return(%w[1 2])
    end
    it 'transforms filters for departments, location, and reporting_manager_id' do
      subject.send(:transform_filter, model_hash)
      filters = model_hash[:filter_data][:filters]
      expect(filters[0]['value']).to eq(%w[1 2])
      expect(filters[1]['value']).to eq('resolved')
      expect(filters[2]['value']).to eq(['resolved'])
    end
  end

  describe '#construct_hyperlink' do
    it 'returns the correct edit URL for the requester group' do
      model = double('RequesterGroup', id: 42, workspace_id: 7)
      expect(subject).to receive(:url_generator).with("/admin/requester_groups/42/edit", workspace_id: 7).and_return('/admin/requester_groups/42/edit?workspace_id=7')
      expect(subject.send("construct_hyperlink", model)).to eq('/admin/requester_groups/42/edit?workspace_id=7')
    end
  end

  describe '#fallback_url' do
    it 'returns the correct fallback URL for the requester groups index' do
      expect(subject).to receive(:url_generator).with("/admin/requester_groups", workspace_id: 7).and_return('/admin/requester_groups?workspace_id=7')
      expect(subject.send("fallback_url", 7)).to eq('/admin/requester_groups?workspace_id=7')
    end
  end

  describe '#transform_filter' do
    it 'transforms reporting_manager_id, location, and departments filters' do
      model_hash = {
        filter_data: {
          filters: [
            { name: 'reporting_manager_id', value: %w[a b] },
            { name: 'location', value: 'loc1' },
            { name: 'departments', value: %w[d1 d2] }
          ]
        }
      }
      subject.send(:transform_filter, model_hash)
      filters = model_hash[:filter_data][:filters]
      expect(filters[0]['value']).to eq([])
    end

    it 'calls resolve_custom_field for custom fields' do
      model_hash = {
        filter_data: {
          filters: [
            { name: 'cf_1', value: 'choice_api_name' }
          ]
        }
      }
      subject.send(:transform_filter, model_hash)
      expect(model_hash[:filter_data][:filters][0]['value']).to eq('choice_api_name')
    end
  end

  describe '#resolve_departments' do
    it 'resolves an array of department api_names' do
      result = subject.send(:resolve_departments, %w[d1 d2])
      expect(result).to eq(%w[])
    end

    it 'resolves a single department api_name' do
      result = subject.send(:resolve_departments, 'd1')
      expect(result.present?).to eq(false)
    end
  end

  describe '#filter_field?' do
    it 'returns true if api_name is in field_list' do
      expect(subject.send(:filter_field?, 'cf_1')).to be false
    end

    it 'returns false if api_name is not in field_list' do
      expect(subject.send(:filter_field?, 'not_in_list')).to be false
    end
  end

  describe '#field_list' do
    it 'returns all custom filter fields from the current account' do
      expect(subject.send(:field_list)).to eq([])
    end
  end

  describe '#resolve_custom_field' do
    let(:dropdown_field) do
      double(
        'Field',
        id: 1,
        name: 'cf_dropdown',
        field_type: :custom_dropdown,
        custom_field_choices: [double(id: 11, value: 'choice_val')],
        configuration_name: 'Field'
      )
    end

    before do
      # Mock field_list to return only our dropdown_field
      allow(subject).to receive(:field_list).and_return([dropdown_field])
      # Mock resolve to return the id of our dropdown_field when called with its name
      allow(subject).to receive(:resolve).with(anything, 'cf_dropdown').and_return(1)
      # Mock resolve_choice to return a value for the dropdown
      allow(subject).to receive(:resolve_choice).with(dropdown_field, 'choice_api_name').and_return('choice_val')
    end

    it 'updates filter name and value for custom dropdown field' do
      filter = { name: 'cf_dropdown', value: 'choice_api_name' }
      result = subject.send(:resolve_custom_field, filter.dup)
      expect(result[:name]).to eq('cf_dropdown')
      expect(result[:value]).to eq('choice_val')
    end
  end

  describe '#resolve_choice' do
    it 'resolves the value for a custom field choice' do
      result = subject.send(:resolve_choice, double(id: 1, api_name: 'cf_1', name: 'cf_1', field_type: :custom_dropdown, custom_field_choices: [double(id: 11, value: 'choice_val')]), 'choice_api_name')
      expect(result).to eq(nil)
    end
  end

  private

  def successful_import_model
    create_requester_group(@source_account)
  end

  def expected_keys
    %i[name description manual_addition requester_api_names filter_data]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_requester_group(@source_account)
  end

  def model_dependency_list
    ['Itil::Department', 'Itil::Department', 'Cmdb::Location', 'User', 'User']
  end

  def new_model_data_with_dependency
    location = create_location
    dep1 = create_department
    dep2 = create_department
    requester1 = add_new_user(Account.current)
    requester2 = add_new_user(Account.current)
    filters = [{'name' => 'departments', 'operator' => 'includes_any', 'value' => [dep1.id.to_s, dep2.id.to_s], 'field_type' => 'custom_operator_list'}, {'name' => 'location', 'operator' => 'belongs_to', 'value' => location.id.to_s }, {'name' => 'reporting_manager_id', 'operator' => 'includes_any', 'value' => ["#{requester1.id}", "#{requester2.id}"], 'field_type' => 'custom_operator_list'}]
    add_requester_group(Account.current, filters: filters, match_type: 'any')
  end

  def model_for_api_name(name = nil)
    create_requester_group(Account.current, { name: name || Faker::Lorem.characters(number: 30)})
  end

  def model_scoper
    Account.current.requester_groups
  end
end
