require 'spec_helper'

describe Admin::PriorityMatricesController do
	include Redis::OthersRedis
	include WorkspaceHelper

	setup :activate_authlogic

	before(:each) { login_admin }

	describe "#Priority Matrix feature is not available" do

		before_all do
			@account.features.priority_matrix.destroy
		end

		it "should not access the Priority Matrix page if there is no feature available" do
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "errors/non_covered_feature"
		end

	end

	describe "#Priority Matrix feature is available" do

		describe "#index" do

			before_all do
				@account.reload.features.priority_matrix.create
			end

			it "should list the Priority Matrix settings" do
				get :index, :format => 'html'
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/index"
				response.body.should =~ /Enable Priority Matrix/
			end

		end

		describe "#toggle_feature" do

			it "should Toggle the feature On and create the fields Urgency and Impact" do
				Helpdesk::TicketField.where("account_id = #{@account.id} and name in ('urgency','impact')").delete_all
				key = Itil::RedisKeys::URGENCY_IMPACT_KEY % {:account_id => @account.id}
				remove_others_redis_key key
				post :toggle_feature, :format => 'html', params: { is_active: "true" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				flash[:notice].should eql I18n.t('priority_matrix.enabled')
				@account.priority_matrix.reload.enabled.should be_truthy
				exists?(Itil::RedisKeys::URGENCY_IMPACT_KEY % {:account_id => @account.id}).should be_truthy
				@account.ticket_fields.where("name in ('urgency', 'impact')").size.should eql 2
			end

			it "should Toggle the feature Off" do
				post :toggle_feature, :format => 'html', params: { is_active: "false" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				flash[:notice].should eql I18n.t('priority_matrix.disabled')
				@account.priority_matrix.reload.enabled.should be_falsey
			end

			it "should Toggle the feature On" do
				post :toggle_feature, :format => 'html', params: { is_active: "true" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				flash[:notice].should eql I18n.t('priority_matrix.enabled')
				@account.priority_matrix.reload.enabled.should be_truthy
				@account.ticket_fields.where("name in ('urgency','impact')").nil?.should be_falsey
			end

			it "should not Toggle the feature On for nil priority_matrix" do
				allow_any_instance_of(PriorityMatrix).to receive(:update_attribute).and_return(false)
				enabled = @account.priority_matrix.reload.enabled
				post :toggle_feature, format: 'html', params: { is_active: "#{!enabled}" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				@account.priority_matrix.reload.enabled.should be_truthy
			end

			it "should not Toggle the feature On for nil priority_matrix with active false" do
				allow_any_instance_of(PriorityMatrix).to receive(:update_attribute).and_return(false)
				enabled = @account.priority_matrix.reload.enabled
				post :toggle_feature, :format => 'html', params: { is_active: "false" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				@account.priority_matrix.reload.enabled.eql?(enabled)
			end

			it "should not Toggle the feature On for nil priority_matrix with StandardError and active true" do
				Helpdesk::TicketField.where("account_id = #{@account.id} and name in ('urgency','impact')").delete_all
				key = Itil::RedisKeys::URGENCY_IMPACT_KEY % {:account_id => @account.id}
				remove_others_redis_key key
				allow_any_instance_of(Admin::PriorityMatricesController).to receive(:set_urgency_impact_redis_key).and_raise(StandardError)
				post :toggle_feature, :format => 'html', params: { is_active: "true" }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				flash[:notice] =~ /"Errors"/
			end
		end

		describe "#toggle_auto_ticket_impact_feature" do

		end

		describe "#update" do

			it "should Update Priority Matrix" do
				@account.priority_matrix.update_attribute(:enabled, true)
				priority_change = "#{TicketConstants::PRIORITY_NAMES_BY_KEY.keys.sample}"
				put :update, :format => 'html', params: { :is_active => "true", :priority_matrix => { "3_3"=>priority_change, "2_3"=>"#{rand(1..4)}", "1_3"=>"#{rand(1..4)}", "3_2"=>"#{rand(1..4)}", "2_2"=>"#{rand(1..4)}", "1_2"=>"#{rand(1..4)}", "3_1"=>"#{rand(1..4)}", "2_1"=>"#{rand(1..4)}", "1_1"=>"#{rand(1..4)}" }, :id => 1 }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				flash[:notice].should eql I18n.t('priority_matrix.settings_saved')
				@account.priority_matrix_values_from_cache.priority_values["3_3"].should eql priority_change
			end

			it "should not Update Priority Matrix when feature is disabled" do
				@account.priority_matrix.update_attribute(:enabled, false)
				priority_initial = @account.priority_matrix_values_from_cache.priority_values["3_3"]
				priority_change = "#{TicketConstants::PRIORITY_NAMES_BY_KEY.keys.sample}"
				put :update, :format => 'html', params: { :is_active => "true", :priority_matrix => { "3_3"=>priority_change, "2_3"=>"#{rand(1..4)}", "1_3"=>"#{rand(1..4)}", "3_2"=>"#{rand(1..4)}", "2_2"=>"#{rand(1..4)}", "1_2"=>"#{rand(1..4)}", "3_1"=>"#{rand(1..4)}", "2_1"=>"#{rand(1..4)}", "1_1"=>"#{rand(1..4)}" }, :id => 1 }
				expect(response).to be_successful
				response.should render_template "admin/priority_matrices/_flash_message"
				@account.priority_matrix_values_from_cache.priority_values["3_3"].eql?(priority_initial).should be_truthy
			end
			
		end
	end
	describe "#ESM priority matrix cases" do

		before_all do
			@account.reload.features.priority_matrix.create
		end

    before(:each) do
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
    end

		it "should Update Priority Matrix of current workspace" do
			priority_change = "#{TicketConstants::PRIORITY_NAMES_BY_KEY.keys.sample}"
      it_ws = Workspace.primary_workspace
			puts "it workspace #{it_ws.inspect}"
			allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
			allow_any_instance_of(Admin::PriorityMatricesController).to receive(:esm_allowed?).and_return(true)
			ws_pm = PriorityMatrix.first
			ws_pm.workspace_id = it_ws.display_id
			ws_pm.save
			ws_pm = PriorityMatrix.find_by(workspace_id: it_ws.display_id)
			put :update, format: 'html', params: { is_active: "true", workspace_id: it_ws.display_id, priority_matrix: { "3_3" => priority_change, "2_3" => "#{rand(1..4)}", "1_3" => "#{rand(1..4)}", "3_2" => "#{rand(1..4)}", "2_2" => "#{rand(1..4)}", "1_2" => "#{rand(1..4)}", "3_1" => "#{rand(1..4)}", "2_1" => "#{rand(1..4)}", "1_1" => "#{rand(1..4)}" }, id: ws_pm&.id, use_route: :workspaces_admin_priority_matrix }
			expect(response).to be_successful
			response.should render_template "admin/priority_matrices/_flash_message"
			flash[:notice].should eql I18n.t('priority_matrix.settings_saved')
			Workspace.current.priority_matrix_values_from_cache.priority_values["3_3"].should eql priority_change
			it_ws.destroy
			ws_pm.workspace_id = nil
			ws_pm.save
		end

		it "should return access denied for global workspace" do
			allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
			allow_any_instance_of(Admin::PriorityMatricesController).to receive(:esm_allowed?).and_return(true)
			ws_pm = PriorityMatrix.first
			put :update, format: 'html', params: { is_active: "true", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, id: ws_pm&.id, use_route: :workspaces_admin_priority_matrix }
			flash[:notice].should eql "You are not allowed to access this page!"
			response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
		end
	end
end