require_relative '../../spec_helper'

describe Itil::PlanningController do
	include Itil::ChangeHelper
	include Itil::ProblemHelper
	include Itil::ReleaseHelper
	include Itil::AdminHelper
	include Itil::PlanningHelper
	include StateFlowHelper

    setup :activate_authlogic 

    before(:each) { login_admin }

		before do
			@account.reload
    end

    #45 test cases as of now
	plans = {
		:problem => [:problem_cause, :problem_impact, :problem_symptom], 
		:change => [:change_reason, :change_impact, :change_plan, :backout_plan], 
		:release =>[:build_plan, :test_plan] 
	}

	plans.each do |type, planning_array|
		let(type.to_sym) { send("create_#{type}") }

		planning_array.each do |plan|

			describe "#update_analysis_for_unsupported_pan " do

				context "Unsupported plan" do

					before do
						@account.reload
					end

					it "should not update #{plan}" do
						allow_any_instance_of(Account).to receive(:features_included?).and_call_original
						allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
						post :update_analysis,  params: (@update_params = construct_plan_params(
							plan: plan,
							type: type.to_s,
							id: send(type).display_id,
							action: :update_analysis))
						send(type).send(plan).should_not be_present
					end
       end
      end
    end
  end

	plans.each do |type, planning_array|

		let(type.to_sym) { send("create_#{type}")}

		planning_array.each do |plan|

			describe "#update_analysis" do

				context "when format is js" do
					before do
						@account.reload
					end
					it "should update #{plan}" do
						post :update_analysis,  params: (@update_params = construct_plan_params(
							:plan => plan, 
							:type => type.to_s, 
							:id => send(type).display_id,
							:action => :update_analysis))
						response.should render_template "itil/shared/analysis/_update_analysis"
					end

				end

				context "when format is html" do
					before do
						@account.reload
					end
					 it "should update #{plan} and redirect to parent" do
					 	post :update_analysis, format: :html, params: (@update_params = construct_plan_params(
							:plan => plan, 
							:type => type.to_s, 
							:id => (type_object = send(type)).display_id,
							:action => :update_analysis))
					 	response.should redirect_to "http://#{@account.host}/itil/#{type.to_s.pluralize}/#{type_object.display_id}"						
					 end

				end

				after :each do
				 	(plan_object = send(type).reload.send(plan)).should_not be_nil
					plan_object.user_id.should be_eql @agent.id
					plan_object.description.should be_eql @update_params[plan.to_sym][:description_html]
				end

			end

			describe "edit and delete actions" do 

				before :each do
					plan_object = [type, "build_#{plan}"].inject(self, :send)
					plan_object.description_html = Faker::Lorem.paragraph
					plan_object.save!
				end

				describe "#edit_analysis" do

					it "should render edit page for #{plan}" do
						get :edit_analysis, params: (edit_params = construct_plan_params(
							:plan => plan,
							:type => type.to_s,
							:id => send(type).display_id))
						response.should render_template "itil/shared/analysis/_edit_analysis"
					end 

				end

				describe "#delete_analysis" do

					context "when destroy is success" do 

						it "should delete #{plan}" do
							post :delete_analysis, params: { :type => plan.to_s, :mod => type.to_s.pluralize, :id => send(type).display_id }, format: :js
							response.should render_template "itil/shared/analysis/_delete_analysis"
							send(type).reload.send(plan).should be_nil
						end

					end

					context "when destroy is failed" do 
						it "should display flash notice 'destroy failed' for #{plan}" do
							allow_any_instance_of(eval("Itil::#{plan.to_s.classify}")).to receive(:destroy).and_return(false)
							post :delete_analysis, params: { :type => plan.to_s, :mod => type.to_s.pluralize, :id => send(type).display_id }, :format => :js
							expect(response).to be_successful
							@item = assigns[:item].send(plan)
							@item.destroyed?.should_not be_truthy
							response.body.should =~ /loading-box:visible/
						end

					end

				end

			end

		end

	end

	release_plans = { release: [:build_plan, :test_plan] }

	release_plans.each do |type, planning_array|
		let(type.to_sym) { send("create_#{type}") }
		planning_array.each do |plan|
			describe "#update_analysis" do
				it "should update #{plan} without nil event_uuid when user presents" do
					allow_any_instance_of(User).to receive(:present?).and_return(true)
					allow_any_instance_of(Itil::Release).to receive(:push_association_to_central).and_return(true)
					post :update_analysis,  params: (@update_params = construct_plan_params(plan: plan, type: type.to_s, id: send(type).display_id, action: :update_analysis))
					expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with('release_update')
				end

				it "should update #{plan} without nil event_uuid when user is not present" do
					allow_any_instance_of(User).to receive(:present?).and_return(false)
					allow_any_instance_of(Itil::Release).to receive(:push_association_to_central).and_return(true)
					post :update_analysis,  params: (@update_params = construct_plan_params(
						plan: plan,
						type: type.to_s,
						id: send(type).display_id,
						action: :update_analysis))
					expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with('release_update')
				end
			end
			describe "#delete_analysis" do
				before :each do
					plan_object = [type, "build_#{plan}"].inject(self, :send)
					plan_object.description_html = Faker::Lorem.paragraph
					plan_object.save!
				end
				it "should delete #{plan} without nil event_uuid when user present" do
					allow_any_instance_of(User).to receive(:present?).and_return(true)
					allow_any_instance_of(Itil::Release).to receive(:push_association_to_central).and_return(true)
					post :delete_analysis, params: { type: plan.to_s, mod: type.to_s.pluralize, id: send(type).display_id }, format: :js
					response.should render_template "itil/shared/analysis/_delete_analysis"
					send(type).reload.send(plan).should be_nil
					expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with('release_update')
				end

				it "should delete #{plan} without nil event_uuid when user not present" do
					allow_any_instance_of(User).to receive(:present?).and_return(false)
					allow_any_instance_of(Itil::Release).to receive(:push_association_to_central).and_return(true)
					post :delete_analysis, params: { type: plan.to_s, mod: type.to_s.pluralize, id: send(type).display_id }, format: :js
					response.should render_template "itil/shared/analysis/_delete_analysis"
					send(type).reload.send(plan).should be_nil
					expect(Search::V2::Utils).not_to receive(:log_and_generate_uuid).with('release_update')
				end
			end
		end
	end

  describe "Planning section field - " do
		before do
			@account.reload
    end

		before_all do
      @account.features.itil_modules.create
			@account.change_fields.custom_fields.destroy_all
    end

		let(:module_name) {"change"}

		it "should create a planning section field" do
			login_admin
			@controller = Itil::ChangeFieldsController.new
			form_field = fetch_itil_custom_fields("change")
			@label = Faker::Lorem.characters(number: 30)
			form_field  << {"type"=>"text", "label"=> @label, "description"=>"", "field_type"=>"planning_field", "active"=>true, "required"=>false, "required_for_closure"=>false, "id"=>nil,
			 "levels"=>[], "action"=>"create", "helptext" => "Helptext for Field #{@label}", "placeholder" => "Placeholder for Field #{@label}"}
	      	Sidekiq::Testing.inline! {
	      		put :update, params: { :jsonData => form_field.to_json }
	      	}
			@account.change_planning_fields.reload.detect{|f| f.label == @label}.should be_truthy
			
		end

		it "should delete a planning section field" do
			login_admin
			@controller = Itil::ChangeFieldsController.new
			form_field = fetch_itil_custom_fields("change")
			@label = Faker::Lorem.characters(number: 30)
			form_field  << {"type"=>"text", "label"=> @label, "description"=>"", "field_type"=>"planning_field", "active"=>true, "required"=>false, "required_for_closure"=>false, "id"=>nil,
			 "levels"=>[], "action"=>"create", "helptext" => "Helptext for Field #{@label}", "placeholder" => "Placeholder for Field #{@label}"}
	      	Sidekiq::Testing.inline! {
	      		put :update, params: { :jsonData => form_field.to_json }
	      	}
	      	form_field = fetch_itil_custom_fields("change")
	      	ch_form_field = fetch_itil_custom_fields("change_planning").last
	      	ch_form_field[:action] = "delete".freeze
	      	form_field << ch_form_field
	      	Sidekiq::Testing.inline! {
	      		put :update, params: { :jsonData => form_field.to_json }
	      	}
			@account.change_planning_fields.reload.detect{|f| f.label == @label}.should be_nil
			
    end

		it "should throw error message when updating a locked field" do
			change = create_change
			state_flow = create_state_flow(1)
      change.state_flow_id = state_flow.id
      change.save!
			state_flow.update(state_properties: { "field_lock_config": { "1": [-1, -2, -3, -4] } })
			post :update_analysis,  params: (@update_params = construct_plan_params(
				plan: "backout_plan",
				type: "change",
				id: change.display_id,
				planning_fields: {"backout_plan" => {"description" => "test_backout_plan"}},
				action: :update_analysis))
			flash[:notice].should eql "Backout Plan can't be modified, since its locked for current status"
      state_flow.destroy
      change.destroy
		end

		it "should update and delete planning field value in change js" do
			field = @account.change_planning_fields.reload.last
	      	description = Faker::Lorem.paragraph
			post :update_analysis, params: (@update_params = construct_plan_params(
									plan: field.name,
									type: "change",
									id: change.display_id,
	       							description: description,
									action: :update_analysis))
	      	change.send(field.name).description.should be_eql description
			response.should render_template "itil/shared/analysis/_update_analysis"

	      	post :delete_analysis, params: (@update_params = construct_plan_params(
									plan: field.name,
									type: "change",
									id: change.display_id,
									format: :js,
									action: :delete_analysis))
			# post :delete_analysis, type: field.name.to_s, mod:  "changes", id: change.display_id, format: :js
			change.reload.send(field.name).should be_nil
			response.should render_template "itil/shared/analysis/_delete_analysis"
		end

		it 'should throw error when user not have privilege for mobile users' do
			field = @account.change_planning_fields.reload.last
			description = Faker::Lorem.paragraph
			role = create_role( { name: Faker::Name.name, privilege_list: %w(view_changes view_problems edit_problems)})
			agent = add_agent(@account, active: 1, role_ids: [role.id])
			allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(agent)
			post :update_analysis, params: (@update_params = construct_plan_params(
				plan: field.name,
				format: :nmobile,
				type: "change",
				id: change.display_id,
				description: description,
				action: :update_analysis))
			expect(JSON.parse(response.body)['access_denied']).to eq(true)
		end
	end
end
