require_relative '../../spec_helper'


module Asset
  RSpec.describe ActivitiesController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ControllerTestHelper)
    include(Cmdb::CmdbTestHelper)

    before do
      setup
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
    end

    it("export activities") do
      stub_private_api
      asset = create_config_item
      Sidekiq::Testing.disable! do
        export_queue = Sidekiq::Queue.new("module_export")
        initial_size = export_queue.size
        get(:export_activities, controller_params(:id => asset.display_id))
        assert_response(:accepted)
        expect(Sidekiq::Queue.new("module_export").size).to(eq((initial_size + 1)))
      end
    ensure
      stub_public_api
    end

    it('export filtered activities') do
      allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
      stub_private_api
      asset = create_config_item
      Sidekiq::Testing.disable! do
        export_queue = Sidekiq::Queue.new('module_export')
        initial_size = export_queue.size
        filter = '[{"condition":"date_range","operator":"is_greater_than","value":"02 Jan, 2024 - 16 Jan, 2024"},{"condition":"event_actors","operator":"include","value":[{"id":97,"value":"Vinothini Radhakrishnan (Me)"}]},{"condition":"discovery_sources","operator":"include","value":[{"id":"Itil::Probe","value":"Discovery Probe"}]}]'
        get(:export_activities, controller_params(id: asset.display_id, filter: filter))
        assert_response(:accepted)
        expect(Sidekiq::Queue.new('module_export').size).to(eq((initial_size + 1)))
      end
    ensure
      stub_public_api
    end

    it 'should not export when user has insufficient workspace privilege' do
      allow_any_instance_of(Account).to receive(:asset_activity_filter?).and_return(true)
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
      stub_private_api
      asset = create_config_item
      get(:export_activities, controller_params(id: asset.display_id))
      response.status.should be_eql(403)
    ensure
      stub_public_api
    end
  end
end
