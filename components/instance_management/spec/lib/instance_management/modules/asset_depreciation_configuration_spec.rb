# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AssetDepreciationConfiguration, instance_management: true do
  include Cmdb::CmdbTestHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'AssetDepreciationConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def model_for_api_name(name = Faker::Name.name)
    depreciation = FactoryBot.build(:cmdb_finance_depreciation, account_id: Account.current.id, name: name)
    depreciation.save
    depreciation
  end

  def model_scoper
    Account.current.cmdb_depreciations
  end

  def successful_import_model
    Account.current.cmdb_depreciations.last
  end

  def expected_keys
    %i[name description depreciation_type months]
  end

  def update_attribute_value
    [:name, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    depreciation = FactoryBot.build(:cmdb_finance_depreciation, account_id: Account.current.id)
    depreciation.save
    depreciation
  end

end
