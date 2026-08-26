require 'spec_helper'

RSpec.describe Itil::CabsController do
  include Itil::ItilModuleHelper
  include AttachmentHelper
  include MobileHelper
	include WorkspacesHelper

  	setup :activate_authlogic

  	let(:user) { add_new_user(@account) }
  	let(:cab) { create_itil_cab}

  	before_all { @account.features.itil_modules.create }

  	before(:each) do
		log_in(@agent)
  	end

	describe 'GET #index' do

		it 'renders index page format html' do
			get :index ,format: 'html'
			response.should render_template 'itil/cabs/index'
			response.body.should =~ /#{@account.cabs.first.name}/
		end

		it 'renders index page format nmobile' do
			get :index ,format: 'nmobile'
			JSON.parse(response.body)["itil_cabs"][0]["name"].eql? @account.cabs.first.name
		end

		it 'should not accessible cabs page to agent has workspace admin permission in multi-workpsace mode' do
			@primary_workspace = Account.current.workspaces.find_by(primary: true)
			secondary_workspace = create_workspace(primary: false, name: Faker::Lorem.word)
			role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: Itil::RolesConstants::WORKSPACE_ADMIN_PRIVILEGES)
			ws_info = {
				workspace_info: [
					{ workspace_id: @primary_workspace.display_id },
					{ workspace_id: secondary_workspace.display_id, observer_of: [], roles: [{ role_id: role.id }] }
				],
				license_type: 1
			}
			test_agent = add_test_esm_agent(@account, ws_info)
			log_in(test_agent)
			get :index, format: 'html'
			expect(response.status).to eq(302)
		end

		it 'should not accessible cabs page to agent has account-wide workspace admin permission' do
			@global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
			@primary_workspace = Account.current.workspaces.find_by(primary: true)
			secondary_workspace = create_workspace(primary: false, name: Faker::Lorem.word)
			role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: Itil::RolesConstants::WORKSPACE_ADMIN_PRIVILEGES)
			ws_info = {
				workspace_info: [
					{ workspace_id: @global_workspace.display_id, observer_of: [], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
					{ workspace_id: @primary_workspace.display_id },
					{ workspace_id: secondary_workspace.display_id }
				],
				license_type: 1
			}
			test_agent = add_test_esm_agent(@account, ws_info)
			log_in(test_agent)
			get :index, format: 'html'
			expect(response.status).to eq(302)
		end
	end

	describe 'GET #edit and #show' do

		it 'show action' do
			get :show, params: { :id => cab.id }
			response.should redirect_to :action => :edit
			response.body.should =~ /redirected/
		end

		it 'edit action' do
			get :edit, params: { :id => cab.id }
			response.should render_template 'itil/cabs/edit'
			response.body.should =~ /#{cab.name}/
		end
	end

	describe 'DELETE #detach_user' do

		it 'detachs the user' do
			cab.populate_agents(:agent_list => "#{user.id}")
			delete :detach_user, params: { :id => cab.id, :user_id => user.id }
			response.body.should be_blank
			response.body.should_not =~/#{user.email}/
		end
	end

	describe 'POST #create' do

		it 'creates a cab' do
			name = Faker::Lorem.characters(number: 30)

			post :create, params: { :itil_cab => {:name => "#{name}",
											  :description => "#{Faker::Lorem.words(number: 10).join(" ")}",
											  },:AgentGroups => {:agent_list => "#{user.id}"}}
			flash[:notice].should =~ /created/
			@account.cabs.find_by(name: name).should_not be nil
		end

		it 'on error renders new template' do
			post :create, params: { itil_cab: {name: cab.name,
											   description: "#{Faker::Lorem.words(number: 10).join(" ")}"}}
			response.should render_template 'itil/cabs/new'
			response.body.should =~ /Name has already been taken/
			@account.cabs.where(name: cab.name).size.should eql 1
		end

		describe '#save_onboarding_progress' do
		  before(:each) do
		    Config.destroy_nuo_progress!
		    Config.clear_cache_for(:nuo_progress)
		  end

		  context 'when can_save_progress? returns false' do
		    it 'should not save onboarding guide progress' do
		      allow(controller).to receive(:can_save_progress?).and_return(false)
		      name = Faker::Lorem.characters(number: 30)
				post :create, params: { itil_cab: {name: "#{name}",
					description: "#{Faker::Lorem.words(number: 10).join(" ")}", }, AgentGroups: {agent_list: "#{user.id}"}}
				@account.cabs.find_by(name: name).should_not be nil
		      expect(Config.nuo_progress).to be_nil
		    end
		  end

		   context 'when can_save_progress? returns true' do
		    it 'should save onboarding guide progress' do
		      allow(controller).to receive(:can_save_progress?).and_return(true)
		      name = Faker::Lorem.characters(number: 30)
				post :create, params: { itil_cab: {name: "#{name}",
					description: "#{Faker::Lorem.words(number: 10).join(" ")}", }, AgentGroups: {agent_list: "#{user.id}"}}
				@account.cabs.find_by(name: name).should_not be nil
		      expect(Config.nuo_progress[:config]['recommended_features']['change_management']).to include({'setup_cab' => true})
		    end
		  end
		end
	end

	describe 'PUT #update' do

		before_all do
			@name = Faker::Lorem.characters(number: 30)
		end

		it 'updates a cab' do
			put :update, params: { :id => cab.id, :itil_cab => {:name => "#{@name}"},:AgentGroups => {:agent_list => ""}}
			flash[:notice].should =~ /updated/
			@account.cabs.find_by(id: cab.id).name.should eql @name
		end

		it 'updates a cab with invalid field' do
			name = Faker::Lorem.characters(number: 30)
			put :update, params: { id: cab.id, itil_cab: {name: name, invalid_field: "#{Faker::Lorem.words(number: 10).join(" ")}" }, AgentGroups: { agent_list: '' }}
			flash[:notice].should =~ /updated/
			@account.cabs.find_by(id: cab.id).name.should eql name
		end

		it 'on error renders edit template' do
      cab_name = create_itil_cab(name: Faker::Lorem.characters(number: 30)).name
			put :update, params: { id: cab.id, itil_cab: {name: cab_name }, AgentGroups: { agent_list: '' }}
			@account.cabs.find_by(id: cab.id).name.should_not eql(cab_name)
			response.should render_template 'itil/cabs/edit'
			response.body.should =~ /Name has already been taken/
		end
	end

	describe 'DELETE #destroy' do
		it 'deletes a cab' do
			delete :destroy, params: { :id => cab.id }
			response.should redirect_to "/itil/cabs"
			flash[:notice].should =~ /deleted/
			@account.cabs.find_by(id: cab.id).should eql nil
		end

  end

	describe Change::CabAgendaDrop do

    before_all do
			@cab_agenda = create_cab_agenda
      @cab_agenda_drop = Change::CabAgendaDrop.new(@cab_agenda)
    end

		it 'should return comments' do
      @cab_agenda.comments.should eql(@cab_agenda_drop.comments)
    end

    it 'should return change id' do
			@cab_agenda_drop.send(:change).id.should eql(@cab_agenda.change_id)
		end
  end

	context 'Cab Export' do
		it 'should populate fields for export' do
			get :configure_export
			expect(response).to be_successful
		end

		it 'should enqueue csv export job', :sidekiq_testing_disable do
			prev_job_count = Sidekiq::Queue.new('module_export').size
			params = {
				'data_hash' => [],
				'export_type' => 'cab',
				'format' => 'csv',
        'exporter_type' => 'cab',
				'export_fields' => { 'name' => 'CAB Name', 'description' => 'Description', 'member_name' => 'Member Name', 'member_email' => 'Member Email', 'date_added' => 'Date Added' }
			}
			post :export, params: params
			msg = I18n.t('export_data.cab_export.info')
			flash[:info].should =~ /#{msg}/
			Sidekiq::Queue.new('module_export').size.should eql prev_job_count + 1
		end

		it 'should not enqueue the same csv export job twice', :sidekiq_testing_disable do
			prev_job_count = Sidekiq::Queue.new('module_export').size
			params = {
				'data_hash' => [],
				'export_type' => 'cab',
				'format' => 'csv',
				'exporter_type' => 'cab',
				'export_fields' => { 'name' => 'CAB Name', 'description' => 'Description', 'member_name' => 'Member Name', 'member_email' => 'Member Email', 'date_added' => 'Date Added' }
			}
			@agent.make_current
			data_export = DataExport.new(status: DataExport::EXPORT_STATUS[:started], source: DataExport::EXPORT_TYPE[:cab], user_id: @agent.id, last_error: nil)
			data_export.save
			post :export, params: params
			msg = I18n.t('export_data.cab_export.already_running')
			session['flash']['flashes']['info'].should =~ /#{msg}/
			Sidekiq::Queue.new('module_export').size.should eql prev_job_count
			data_export.destroy
    end

    it 'should complete the cab data export successfully' do
    	stub_attachment_virus_check
			Sidekiq::Testing.inline! do
				params = {
					'data_hash' => [],
					'export_type' => 'cab',
					'format' => 'csv',
					'exporter_type' => 'cab',
					'export_fields' => { 'name' => 'CAB Name', 'description' => 'Description', 'member_name' => 'Member Name', 'member_email' => 'Member Email', 'date_added' => 'Date Added' }
				}
				@agent.make_current
				post :export, params: params
        expect(@agent.data_exports.of_type(:cab).last.status).to be_eql(DataExport::EXPORT_STATUS[:completed])
    end
	end

	describe 'Private' do
		before_all do
			@cab_controller = Itil::CabsController.new
			@account.make_current
			@cab_controller.instance_variable_set(:@current_account, @account)
    end

    before do
			allow_any_instance_of(Account).to receive(:current_account).and_return(@account)
    end

		it 'process item' do
			@cab_controller.instance_variable_set(:@item, cab)
			allow_any_instance_of(Itil::CabsController).to receive(:params).and_return({AgentGroups: {agent_list: "#{user.id}"}})
			item = @cab_controller.send(:process_item)
			item.should be_eql true
		end

		it 'after destroy url' do
			allow_any_instance_of(Itil::CabsController).to receive(:itil_cabs_path).and_return('itil/cab'.freeze)
			cab_path = @cab_controller.send(:after_destroy_url)
			cab_path.should_not be_blank
		end

		it 'scoper' do
			cabs = @cab_controller.send(:scoper)
			cabs.include?(cab)
		end

		it 'nscname' do
			item = @cab_controller.send(:nscname)
			item.should be_eql "itil_cab".freeze
		end

		it 'item url' do
			allow_any_instance_of(Itil::CabsController).to receive(:itil_cabs_path).and_return("itil/cab".freeze)
			item_url = @cab_controller.send(:item_url)
			item_url.should_not be_blank
		end

	end

	context "Mobile API" do

    before(:each) do
      api_login
    end

    it "index" do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      get :index
      properties = ["created_at", "id", "name"]
      expect(response).to be_successful
      json_response["itil_cabs"].should_not be_nil
      json_response["itil_cabs"].each{ |res|
        res.should include_all(properties)
      }
    end
	end

	it 'should not render 404 when accessed from global ws' do

		allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
    allow(Workspace).to receive(:single_workspace_mode).and_return(true)
		get :index
		expect(response.status.eql?(404)).to eq(false)
  end
  end
end
