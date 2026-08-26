# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::ReleaseTaskFieldConfiguration, type: :helper, instance_management: true do

  it_should_behave_like :ConfigurationActions, {module_name: 'ReleaseTaskFieldConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  let(:configuration) { described_class.new }

  describe '#construct_hyperlink' do
    let(:model) { instance_double('Model', workspace_id: 123) }

    it 'constructs the correct hyperlink for release task fields' do
      expected_url = '/ws/123/admin/form_fields/release#task_fields'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end

    it 'uses the workspace_id from the model' do
      model = instance_double('Model', workspace_id: 456)
      expected_url = '/ws/456/admin/form_fields/release#task_fields'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end
  end

  describe '#fallback_url' do
    it 'constructs the correct fallback URL with given workspace_id' do
      workspace_id = 789
      expected_url = '/ws/789/admin/form_fields/release#task_fields'
      expect(configuration.send(:fallback_url, workspace_id)).to eq(expected_url)
    end

    it 'handles different workspace_id values' do
      workspace_id = 101
      expected_url = '/ws/101/admin/form_fields/release#task_fields'
      expect(configuration.send(:fallback_url, workspace_id)).to eq(expected_url)
    end

    it 'returns a string with the correct format' do
      workspace_id = 999
      result = configuration.send(:fallback_url, workspace_id)
      expect(result).to be_a(String)
      expect(result).to match(%r{^/ws/\d+/admin/form_fields/release#task_fields$})
    end
  end

  private

  def successful_import_model
    Account.current.release_task_form.create_field(field_data, true)
  end

  def expected_keys
    %i[name label type default deleted required visible editable column_type_blob internal placeholder field_options choices]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    Account.current.release_task_form.create_field(field_data, true)
  end

  def field_data
    choice1_name = Faker::Lorem.word
    choice2_name = Faker::Lorem.word
    {
      label: Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: [
        {
          internal_name: choice1_name,
          value: choice1_name,
          position: 1
        },
        {
          internal_name: choice2_name,
          value: choice2_name,
          position: 2
        }
      ]
    }
  end
end
