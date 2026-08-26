# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AssetTypeConfiguration, instance_management: true do
  include Cmdb::CmdbTestHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'AssetTypeConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe '#construct_hyperlink' do
    let(:module_handler) { described_class.new }
    let(:ci_type) { Account.current.ci_types.first }
    let(:old_state) { ci_type.disabled }

    after do
      ci_type.update(disabled: old_state)
    end

    it 'returns the generic hyperlink when the model is disabled' do
      ci_type.update(disabled: true)
      result = module_handler.send(:construct_hyperlink, ci_type)
      expect(result).to eq('/cmdb/ci_types')
    end

    it 'returns the edit hyperlink when the model is enabled' do
      ci_type.update(disabled: false)
      result = module_handler.send(:construct_hyperlink, ci_type)
      expect(result).to eq("/cmdb/ci_type_fields/#{ci_type.id}/edit")
    end
  end

  private

  def successful_import_model
    Account.current.ci_types.first
  end

  def expected_keys
    %i[name label description is_default disabled ref_id parent_ci_type_api_name ancestors]
  end

  def update_attribute_value
    [:label, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    create_ci_type
  end

  def new_model_data_with_dependency
    parent_ci_type = create_ci_type({account_id: Account.current.id})
    create_ci_type({account_id: Account.current.id, parent_ci_type: parent_ci_type.id, ancestry: 1 })
  end

  def model_dependency_list
    %w(Cmdb::CiType)
  end

  def model_for_api_name(label = nil)
    allow_any_instance_of(InstanceManagement::Modules::AssetTypeConfiguration).to receive(:validate_ancestor).and_return(true)
    ci_type_name = 'IM testing CiType'
    parent_ci_type = Account.current.ci_types.find_by(label: ci_type_name) || create_ci_type(label: ci_type_name, account_id: Account.current.id)
    previous_account = Account.current
    @target_account.make_current
    Account.current.ci_types.find_by(label: ci_type_name) || create_ci_type(label: ci_type_name, account_id: @target_account.id)
    previous_account.make_current
    create_ci_type(account_id: Account.current.id, parent_ci_type: parent_ci_type.id, ancestry: 1, label: label)
  end

  def model_scoper
    Account.current.ci_types
  end

  def update_api_name_attribute(model)
    model.update(label: Faker::Name.name)
  end

  def api_name_attribute
    :label
  end

  def expect_api_name_result(target_model_hash, export_hash)
    [:name, :ref_id, :ancestors].each do |key| 
      target_model_hash.delete(key)
      export_hash.delete(key)
    end
    expect(JsonCompare.get_diff(target_model_hash, export_hash)).to eq({})
  end

  def max_name_length
    50
  end
end
