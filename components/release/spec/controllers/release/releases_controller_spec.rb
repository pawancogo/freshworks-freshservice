require_relative '../../spec_helper'
require("#{Rails.root}/components/release/app/controllers/release/releases_controller.rb")
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
module Release
  RSpec.describe ReleasesController, type: :controller, v2_controller: true do
    routes { Release::Engine.routes }
    include(::Itil::ReleaseHelper)
    include(::ReleaseTestHelper)
    include(::ControllerTestHelper)
    include(::Itil::AdminHelper)
    include(::AttachmentHelper)
    @@setup = nil
    before do
      setup
      Sidekiq::Worker.clear_all
      unless @@setup then
        common_setup
        @@setup = true
      end
    end
    def common_setup
      puts("Before all block is calling")
      build_access_control_items
    end
    def wrap_cname(params)
      params
    end
    def release
      release = (Itil::Release.last or create_release(release_params))
      release
    end
    def requester
      user = (User.where("id != #{@agent.id} and helpdesk_agent = false and deleted = 0 and blocked = 0").first or add_new_user(@account))
      user
    end
    def update_release_params_hash
      agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      subject = Faker::Lorem.words(number: 10).join(" ")
      description = Faker::Lorem.paragraph
      @update_group ||= create_group_with_agents(@account, :agent_list => ([agent.id]))
      params_hash = { :release_type => 1, :description => description, :subject => subject, :priority => 1, :agent_id => agent.id, :status => 1, :planned_start_date => "2018-01-10T00:00:00Z", :planned_end_date => "2018-01-11T00:00:00Z", :group_id => @update_group.id }
      params_hash
    end
    def release_params
      @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
      params_hash = { :subject => ("New Release #{(Time.zone.now.to_f * 1000).to_i}"), :status => 1, :priority => 1, :release_type => 1, :planned_start_date => DateTime.now.utc.iso8601, :planned_end_date => DateTime.now.days_since(1).utc.iso8601, :agent_id => @agent.id, :group_id => @create_group.id, :description => ({ "description_html" => "<p>Testing</p>" }) }
      params_hash
    end
    context '#show' do
      context 'when itam_powered_from_device42 is enabled' do
        include_examples 'api for associated_cis_and_services_ids', module_name: :release, type: 'RELEASE'
      end
    end
    def enable_move_ws_checks

      @agent.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
      end
      @agent.workspace_privileges.create(:workspace_id => Workspace.primary_workspace_display_id)

    end
    def disable_move_ws_checks

      @agent.workspace_privileges.find_by(:workspace_id => Workspace.primary_workspace_display_id).try(:destroy)

    end
    def make_release_field(field_type, required)
      @account.release_fields.find_by(:field_type => field_type).update(:required => required)
    end

    context '#description case' do

      before do
        allow_any_instance_of(Release::ApiValidation).to receive(:valid?).and_return(true)
      end

    end

    describe '#attachments' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      context 'valid' do

      end

      context 'invalid' do

      end
    end

    context '#export cases' do
        it('export case for msp') do
          stub_private_api
          allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
          allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
          allow(Portal).to receive(:current).and_return(Portal.first)
          allow_any_instance_of(Portal).to receive(:portal_url).and_return(Portal.first.account.full_domain)
          allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
          allow_any_instance_of(Release::ReleasesController).to(receive(:validate_export_params).and_return(true))
          allow_any_instance_of(Release::ReleasesController).to(receive(:sanitize_export_params).and_return(true))
          allow_any_instance_of(Release::ReleasesController).to(receive(:main_portal?).and_return(false))
          params = get_export_params('RELEASE', 'release/releases')
          params.transform_keys! { |key| (key == 'problem') ? 'release' : key }
          allow_any_instance_of(Release::ReleasesController).to receive(:params).and_return(params)
          post(:export, controller_params(version: 'private', type:'RELEASE'))
          expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Portal.current.portal_url)
        end
        it('export case for non msp') do
          stub_private_api
          allow(Account.current).to receive(:msp_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:export_pcr_portal_url_required?).and_return(true)
          allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
          allow_any_instance_of(Release::ReleasesController).to(receive(:validate_export_params).and_return(true))
          allow_any_instance_of(Release::ReleasesController).to(receive(:sanitize_export_params).and_return(true))
          params = get_export_params('RELEASE', 'release/releases')
          params.transform_keys! { |key| (key == 'problem') ? 'release' : key }
          allow_any_instance_of(Release::ReleasesController).to receive(:params).and_return(params)
          post(:export, controller_params(version: 'private', type:'RELEASE'))
          expect(::Export::Base.jobs.first['args'].first['portal_url']).to eq(Account.current.full_domain)
        end
      end

    context 'when agent tries to create release in global workspace' do
      it 'should return 400 and not allow the user to create release' do
        params = release_params
        params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

        post :create, params: construct_params({ type: 'RELEASE' }, params)[:params]

        assert_response(400)
        match_json([bad_request_error_pattern(:workspace_id, 'Not a valid Workspace', code: :invalid_value)])
      end
    end
  end
end
