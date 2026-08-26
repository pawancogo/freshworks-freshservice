# frozen_string_literal: true

require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationInstallationsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(Software::ApplicationsTestHelper)
    include(Software::ApplicationInstallationsTestHelper)
    include(JsonPattern)
    before { setup }

    it('Create application installation with Virtual machine assets') do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:virtual_machine]).id
      asset = create_config_item(ci_type_id: ci_type_id)
      installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(installation_params))
      assert_response(201)
      expect(app.installed_machines).not_to be_empty
    end

    it('Verify validation error thrown if the asset is not a virtual machine, computer or host asset type') do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id
      asset = create_config_item(ci_type_id: ci_type_id)
      installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(installation_params))
      assert_response(400)
      expect(app.installed_machines).to be_empty
    end

    describe 'Software installation for Host Asset' do
      before_all do
        Account.current.enable_cloud_host_software!
      end

      it 'Create application installation with Host assets' do
        app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:host]).id
        asset = create_config_item(ci_type_id: ci_type_id)
        installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
        post(:create, construct_params(installation_params))
        assert_response(201)
        expect(app.installed_machines).not_to be_empty
      end

      it 'Create application installation with VMware VCenter Host assets' do
        app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
        ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_host]).id
        asset = create_config_item(ci_type_id: ci_type_id)
        installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
        post(:create, construct_params(installation_params))
        assert_response(201)
        expect(app.installed_machines).not_to be_empty
      end
    end

    it 'Should not create application installation with Host assets when erm flag is disabled' do
      app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))
      ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:host]).id
      asset = create_config_item(ci_type_id: ci_type_id)
      installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
      post(:create, construct_params(installation_params))
      assert_response(400)
      expect(app.installed_machines).to be_empty
    end
  end
end
