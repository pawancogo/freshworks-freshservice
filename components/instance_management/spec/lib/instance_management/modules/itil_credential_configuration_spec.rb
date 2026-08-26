# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ItilCredentialConfiguration, instance_management: true do
  include CredentialStoreHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'ItilCredentialConfiguration', _partial_status: false, _partial_status: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should test verify_all_configurations method' do
    described_class.new.safe_send(:verify_all_configurations)
  end

  private

  def successful_import_model
    create_credential({ credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'],  credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } })
  end

  def expected_keys
    %i[name credential_type active oauth_token credential_data]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_credential({ credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'],  credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } })
  end

  def model_for_api_name(name = Faker::Name.name)
    create_credential({name: name, credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'],  credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } })
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  def model_scoper
    Itil::Credentials.where(workspace_id: Workspace.current.display_id)
  end
end
