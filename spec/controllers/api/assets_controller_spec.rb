# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Freshrelease::AssetsController do
  include FreshreleaseHelper
  include Cmdb::CmdbTestHelper
  let(:asset) { create_config_item(ci_type_id: @account.ci_types.services.id) }

  let(:auth_header) do
    generate_fr_jwt
  end

  before_all do
    @installed_app_data = Integrations::InstalledApplication.create(application: Integrations::Application.find_by(name: 'freshrelease'), configs: { inputs: { domain: 'test.freshrelease-dev.com' } })
    @agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] }).make_current
  end

  before(:each) do
    Current.private_api = true
    @agent.make_current
    request.headers['Authorization'] = "Token #{auth_header}"
    request.headers['run-as-user'] = @agent.email
    request.env['HTTP_ACCEPT'] = 'application/json'
    allow_any_instance_of(Account).to receive(:installed_app_data).and_return(@installed_app_data)
  end

  describe 'thows access dienied if not access to parent' do
    before do
      allow_any_instance_of(Freshrelease::AssociationsController).to(receive(:public_api?).and_return(true))
    end

    it 'should return 404' do
      delete :unlink, format: :json, params: {'version' => 'private', 'fr_type' => 'project', 'id' => asset.display_id, 'fr_entity_id' => 'FR'}, content_type: 'application/json'
      expect(response.status).to eq(404)
    end
  end
end
