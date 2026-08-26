require_relative '../../spec_helper'

describe Itil::ItTasksController do
	include TicketHelper
	include RolesHelper
	include GroupHelper
	include TaskHelper
	include Itil::ItilModuleHelper
	include Itil::ChangeHelper
	include Itil::ProblemHelper
	include Itil::ReleaseHelper
  	include WorkspacesHelper

    setup :activate_authlogic
    @supported_actions = []

    before_all { @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'IT Agent')&.id}) }
    before(:each) { log_in(@agent) }

	let(:task_module_object) { send("create_ticket") }

	let(:all_tasks) {
			(1..(@tasks_count || 1)).inject([]){ |result|
				result << create_task(
	    			user_id: @agent.id,
	    			taskable_id: task_module_object.id,
	    			taskable_type:  'Helpdesk::Ticket',
	    			title: Faker::Lorem.sentence,
	    			description: Faker::Lorem.paragraph,
	    			status: @task_status,
	    			owner_id: @agent.id)
			}
		}

		%w(mygrouptasks mytasks myticketstasks alltickettasks allchangetasks).each do |filter_on|
			if filter_on == "myticketstasks" 
				let(:task_module) { send("create_ticket", { :responder_id => @agent.id }) }
			end

		before_all do
	    	@test_group = create_group(@account)
	    	@test_group.agents << @agent
		end

			%W(duetoday upcoming overdue completed).each do |type|

				let("#{type}_tasks".to_sym) {
					due_time = Time.now
					status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
					if type == 'upcoming'
						due_time =  due_time + 3600
					elsif type == 'overdue'
						due_time = due_time - 3600
					elsif type == 'completed'
						due_time =  due_time + 3600
						status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
					end

					(1..(@tasks_count || 1)).inject([]){ |result|
						result << create_task(
								:user_id => @agent.id,  :taskable_id => task_module.id, :taskable_type =>  "Helpdesk::Ticket",
	              :title => Faker::Lorem.sentence, :description => Faker::Lorem.paragraph,  :status => status,
	              :due_date => due_time, :owner_id => @agent.id, :group_id => @test_group.id)
					}
					puts "Tasks Created"
				}

				describe "#filter #{filter_on} of #{type} tasks" do
					before_all do
						@tasks_count = 1
					end

					it "should get tasks list of specific tasks without filters applied" do
						tasks_list = send("#{type}_tasks")
						if type == 'upcoming'
              allow(@controller).to receive(:sorted_key_exists).and_return(true)
						end

						applied_filters = {}
						if filter_on == 'alltickettasks' || filter_on == 'allchangetasks'
							for privilege_itr in 1..3
								if filter_on == 'alltickettasks'
									if privilege_itr == 1
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true)
									elsif privilege_itr == 2
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
		    							allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(true)
		    						else
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
		    							allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(false)
									end
								elsif filter_on == 'allchangetasks'
									if privilege_itr == 1
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(true)
									elsif privilege_itr == 2
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(false)
		    							allow_any_instance_of(User).to receive(:group_changes_permission).and_return(true)
		    						else
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(false)
		    							allow_any_instance_of(User).to receive(:group_changes_permission).and_return(false)
									end
								end
								post :filter, params: { :filter_name => type, :on => filter_on, :applied_filters => applied_filters.to_json }
								tasks_list.each do |itil_task|
									response.body.should =~ /#{itil_task.title}/ unless response.body.include? "You have no"
								end
							end
						else
							post :filter, params: { :filter_name => type, :on => filter_on, :applied_filters => applied_filters.to_json }
							tasks_list.each do |itil_task|
								response.body.should =~ /#{itil_task.title}/
							end
						end
					end

					it "should get tasks list of specific tasks with filters applied" do
						tasks_list = send("#{type}_tasks")
						if type == 'upcoming'
							allow(@controller).to receive(:sorted_key_exists).and_return(true)
						end

						applied_filters = {}
						applied_filters[:group_id] = [@test_group.id]
						applied_filters[:owner_id] = [@agent.id]

						if filter_on == 'alltickettasks' || filter_on == 'allchangetasks'
							for privilege_itr in 1..3
								if filter_on == 'alltickettasks'
									if privilege_itr == 1
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true)
									elsif privilege_itr == 2
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
		    							allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(true)
		    						else
										allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
		    							allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(false)
									end
								elsif filter_on == 'allchangetasks'
									if privilege_itr == 1
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(true)
									elsif privilege_itr == 2
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(false)
		    							allow_any_instance_of(User).to receive(:group_changes_permission).and_return(true)
		    						else
										allow_any_instance_of(User).to receive(:all_changes_permission?).and_return(false)
		    							allow_any_instance_of(User).to receive(:group_changes_permission).and_return(false)
									end
								end
								post :filter, params: { :filter_name => type, :on => filter_on, :applied_filters => applied_filters.to_json }
								tasks_list.each do |itil_task|
									response.body.should =~ /#{itil_task.title}/   unless response.body.include? "You have no"
								end
							end
						else
							post :filter, params: { :filter_name => type, :on => filter_on, :applied_filters => applied_filters.to_json }
							tasks_list.each do |itil_task|
								response.body.should =~ /#{itil_task.title}/
							end
						end
					end
		    end
			end
		end

		# Freshrelease tasks are shown only with the my tasks filter.
		%W(mytasks).each do |filter_on|

			# Going with upcoming filter here since it encompasses all the logical points of integrating freshrelease issues with freshservice tasks.
			%W(upcoming).each do |type|

				let("#{type}_tasks_freshrelease".to_sym) do
					due_time = Time.now + 120 # We add some time to current time, so it doesn't become overdue when the controller call is made
					status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
					[] << create_task( user_id: @agent.id, taskable_id: task_module.id, taskable_type: "Helpdesk::Ticket", title: Faker::Lorem.sentence,
								description: Faker::Lorem.paragraph, status: status, due_date: due_time, owner_id: @agent.id, group_id: @test_group.id )
				end

				describe "#filter #{filter_on} of #{type} tasks with freshrelease integration enabled" do
					it "should get freshservice tasks along with freshrelease tasks without filters applied" do
						# Arrange - Mock freshrelease data and api results and other need data
						# Create a itildesk task to be shown along with freshrelease tasks.
						@account.add_feature(:freshrelease)
						@account.reset_feature_from_cache_variable
						tasks_list = send("#{type}_tasks_freshrelease")
						fr_app = Integrations::InstalledApplication.new
						fr_app.configs = {inputs: {domain: "test.padayappa.in", agents: [], projects: []}}
						allow_any_instance_of(Account).to receive(:installed_app_data).and_return(fr_app, fr_app)
						allow_any_instance_of(Account).to receive(:fr_app).and_return(fr_app)

						# Generate random titles for freshrelease issues to be verified later.
						fr_issue_titles = [Faker::Lorem.sentence, Faker::Lorem.sentence, Faker::Lorem.sentence]

						# Freshrelease handles the filtering logic hence we can just mock the api with results we want to test with.
						allow(@controller).to receive(:make_api).and_return(
							{status: 200, body: {"issues" => [
																{"id" => 98599, "key" => "DP-1", "title" => fr_issue_titles[0], "name" => fr_issue_titles[0], "owner_id" => 4965, "start_date" => (Time.zone.now - 3600).to_s, "end_date" => (Time.zone.now + 3600).to_s, "due_by" => (Time.zone.now + 3600).to_s, "reporter_id" => 4965,
																	"created_at" => Time.zone.now.beginning_of_day.to_s, "description" => "", "resolved" => false, "resolved_at" => nil, "issue_type" => "User story", "status" => "Open", "priority" => "-", "status_category" => "Yet to start"},
																{"id" => 98599, "key" => "DP-2", "title" => fr_issue_titles[1], "name" => fr_issue_titles[1], "owner_id" => 4965, "start_date" => (Time.zone.now - 3600).to_s, "due_by" => nil, "reporter_id" => 4965,
																	"created_at" => Time.zone.now.beginning_of_day.to_s, "description" => "", "resolved" => false, "resolved_at" => nil, "issue_type" => "User story", "status" => "Open", "priority" => "-", "status_category" => "Yet to start"},
															],
													"users" => [{"id" => 4965, "name" => "Agent", "email" => @agent.email, "account_admin" => true, "confirmed" => false, "status" => 1}],
													"projects" => [{"id" => 3214, "name" => "Dummy Project", "label" => nil, "key" => "DP"}]}}
							)

						# Act
						post :filter, params: { filter_name: type, on: filter_on, applied_filters: {}.to_json }
						# Assert - verify if the mocked data is rendered in the UI
						# Verfiy the ititldesk task
						tasks_list.each do |itil_task|
							response.body.should =~ /#{itil_task.title}/
						end
						# Verfiy the freshrelease task
						response.body.should =~ /#{fr_issue_titles[0]}/

						@account.remove_feature(:freshrelease)
						@account.reset_feature_from_cache_variable
						tasks_list.first.destroy
					end
				end
			end
		end

	describe "#filter allarchivedtickettasks of completed tasks" do
		it "should get tasks list" do
			ticket = create_ticket({ticket_type: TicketConstants::INCIDENT, status: 5})
			ticket.updated_at = 2.years.ago
			ticket.save
			allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
			allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
			Archive::TicketWorker.new.perform(ticket.id)
			task = create_itil_task({user_id: @agent.id, taskable_id: ticket.id, taskable_type: TicketConstants::ARCHIVED_TICKET_MODEL, title: Faker::Lorem.sentence, description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], owner_id: @agent.id})
			task.send(:set_closed_at)
			task.save!(validate: false)
			for privilege_itr in 1..5
				set_privileges(privilege_itr)
				post :filter, params: { filter_name: 'completed', on: 'allarchivedticketstasks', applied_filters: {}.to_json }
				response.body.should =~ /#{task.title}/ unless response.body.include?('You have no') || response.body.include?('You are being')
			end
		end
	end

	def set_privileges(privilege_itr)
		if privilege_itr == 1
			allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true)
		elsif privilege_itr == 2
			allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
			allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(true)
		elsif privilege_itr == 3
			allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
			allow_any_instance_of(Agent).to receive(:group_tickets_permission).and_return(false)
		elsif privilege_itr == 4
			allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(true)
			allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(false)
		else

		end
	end

		describe "#my_tasks nmobile" do
			before_all { @tasks_count = 1 }
			it "should get tasks list" do
				tasks = all_tasks
				tasks_count = @account.itil_tasks.by_module(CommonConstants::ATTACH_MODULES).my_open_tasks(@agent).count
			    get :my_tasks, params: { :task_type => 'open', :page => [(tasks_count.to_f / 20).ceil.to_i, 1].max }, :format => 'nmobile'
			    response.body.should =~ /#{tasks[0].title}/
      end
   end

		describe "#index it_tasks.json" do
		before_all { @tasks_count = 5 }
		it "should get tasks list" do
			all_tasks
			get :index, :format => 'json'
			all_tasks.each { |itil_task| response.body.should =~ /#{itil_task.description}/ }
		end

		it "should get tasks list in nmobile" do
			all_tasks
			get :index, :format => 'nmobile'
			expect(response).to be_successful
		end
	end

	let_it_be(:rest_role) { create_all_restricted_role }
	let_it_be(:rest_agent) do
		add_agent(@account, { name: Faker::Name.name,
								email: Faker::Internet.email,
								active: 1,
								agent: 1,
								user_roles_attributes: [{ role_id: rest_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] })
	end

	%W(ticket change problem release).each do |module_type|
	  describe "#mark_as_completed for #{module_type}" do
	    let_it_be(:module_object) { send("create_#{module_type}", {owner_id: @agent.id}) }
    	let_it_be(:task) {
    		create_task(
    			user_id: @agent.id,
    			taskable_id: module_object.id,
    			taskable_type: module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}",
    			title: Faker::Lorem.sentence,
    			description: Faker::Lorem.paragraph,
    			status: @task_status,
    			owner_id: rest_agent.id)
    	}

    	let_it_be(:task_new) {
    		create_task(
    			user_id: @agent.id,
    			taskable_id: module_object.id,
    			taskable_type: module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}",
    			title: Faker::Lorem.sentence,
    			description: Faker::Lorem.paragraph,
    			status: @task_status,
    			owner_id: nil)
	    	}

    	context "when the task is completed by owner" do
			it "should close the task" do
				log_in(rest_agent)
    			put :mark_as_completed, format: :json, params: { :module => module_type.pluralize, :id => task.id, "#{module_type}_id".to_sym => module_object.display_id }
    			task.reload.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
    		end
    		it "should not close the task other user task" do
    			log_in(rest_agent)
    			put :mark_as_completed, params: { :module => module_type.pluralize, :task_id => task_new.id, :id => module_object.display_id }
    			task_new.reload.status.should_not be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
    		end
			it "should not close the task for closed ticket, when json format request" do
				log_in(rest_agent)
				new_task = task_new
				if module_type.eql?"ticket".freeze
					module_object.status = ::Ticket::TicketField::TicketStatus::CLOSED
					module_object.skip_closure_rules = true
				elsif module_type.eql?"change".freeze or module_type.eql?"problem".freeze
					module_object.status =	"Itil::#{module_type.titleize}Constants::CLOSED".constantize
					module_object.skip_closure_rules = true if module_type.eql?"problem"
				else
					module_object.status = Itil::ReleaseConstants::COMPLETED
				end
				module_object.save
    			put :mark_as_completed, params: { :module => module_type.pluralize, :id => new_task.id, "#{module_type}_id".to_sym => module_object.display_id }, :format => :json
				task_new.reload
				if module_type.eql?"change".freeze
				   task_new.status.should_not be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
				   task_new.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
				else
				   task_new.status.should_not be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
				   task_new.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
				end
    		end
    	end
	  end
	end

    #117 Test cases
    #Need to DRY it out.
    %W(ticket change problem release).each do |module_type|

    	context "when module_type is #{module_type}" do

	    	let(:module_object) { send("create_#{module_type}") }

	    	let(:task) {
	    		create_task(
	    			user_id: @agent.id,
	    			taskable_id: module_object.id,
	    			taskable_type: module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}",
	    			title: Faker::Lorem.sentence,
	    			description: Faker::Lorem.paragraph,
	    			status: @task_status,
	    			owner_id: @owner_id)
	    	}

			let(:tasks) {
				(1..(@tasks_count || 1)).inject([]){ |result|
					result << create_task(
		    			user_id: @agent.id,
		    			taskable_id: module_object.id,
		    			taskable_type: module_type.eql?('ticket') ? 'Helpdesk::Ticket' : "Itil::#{module_type.capitalize}",
		    			title: Faker::Lorem.sentence,
		    			description: Faker::Lorem.paragraph,
		    			status: @task_status,
		    			owner_id: @owner_id)
				}
			}

		    describe "#index" do

		    	before_all { @tasks_count = 5 }

		    	it "should get tasks list" do
		    		tasks
		    		get :index, params: { "#{module_type}_id".to_sym => module_object.display_id }, :format => 'json'
		    		tasks.each { |itil_task| response.body.should =~ /#{itil_task.description}/ }
				end

		    end

		    describe "#new" do
		    	it "should render new template for nmobile" do
			    	get :new, :format => "nmobile"
			    	expect(response).to be_successful
			    end
		    end

		    describe "#edit" do
		    	it "should render edit task" do
		    		task
			    	get :edit, :format => "nmobile", params: { id: task.id }
					expect(response).to be_successful
			    end
		    end

		    describe "#create" do

		    	context "when format is js" do

			    	it "should create new itil task" do
			    		post :create,
			    			params: { :it_task => (task_params = create_or_update_task_params),
				    		:id => module_object.display_id,
				    		:module => module_type.pluralize },
				    		:format => 'js'
				    	module_object.itil_tasks.find_by(description: task_params[:description]).should_not be_nil
				    	response.should render_template "itil/it_tasks/_new_task"
		    		end

		    	end

		    	context "when format is json" do

			    	it "should create new itil task" do
			    		post :create,
			    			params: { :it_task => (task_params = create_or_update_task_params(true)),
				    		"#{module_type}_id".to_sym => module_object.display_id },
				    		:format => 'json'
						data = JSON.parse response.body
						data['success'].should be true
						data['item']['it_task']['description'].should  == task_params[:description]
						module_object.itil_tasks.find_by(description: task_params[:description]).should_not be_nil
		    		end

          end

					context "when format is nmobile" do
						it "should create new itil task" do
							post :create,
									 params: { :it_task => (task_params = create_or_update_task_params(true)),
									 "#{module_type}_id".to_sym => module_object.display_id,
									 :id => module_object.display_id,
									 :module => module_type.pluralize },
									 :format => 'nmobile'
							data = JSON.parse response.body
							data['success'].should be true
							data['item']['it_task']['description'].should  == task_params[:description]
							module_object.itil_tasks.find_by(description: task_params[:description]).should_not be_nil
						end

						it "when task.save gives false" do
							task
							allow_any_instance_of(Itil::ItTask).to receive(:save!).and_return(false)
							errors = ActiveModel::Errors.new(Itil::ItTask.new)
				    		error_msg = 'Error in saving data'
				    		errors.add(:base, error_msg)
							allow_any_instance_of(Itil::ItTask).to receive(:errors).and_return(errors)
							post :create,
									 params: { :it_task => (task_params = create_or_update_task_params(true)),
									 "#{module_type}_id".to_sym => module_object.display_id,
									 :id => module_object.display_id,
									 :module => module_type.pluralize },
									 :format => 'nmobile'
							data = JSON.parse response.body
							data['success'].should be false
							data['errors'].should be_eql({'base' => [error_msg]})
						end

					end

		    end

		    describe "#update" do

		    	context "when the format is js" do

		    		context "when task is not my task" do

			    		it "should update itil_tasks and render update_task" do
			    			put :update,
				    			params: { :itil_it_task => (task_params = create_or_update_task_params),
					    		:id => module_object.display_id,
					    		:module => module_type.pluralize,
					    		:task_id => task.id },
					    		:format => 'js'
				    		task.reload.description.should == task_params[:description]
				    		response.should render_template "itil/it_tasks/_update_task"
			    		end

			    	end

			    	context "when task is my task" do

			    		before_all { @owner_id = @agent.id }

			    		it "should update itil_tasks and render update_my_task" do
			    			put :update,
				    			params: { :itil_it_task => (task_params = create_or_update_task_params),
					    		:id => module_object.display_id,
					    		:module => module_type.pluralize,
					    		:task_id => task.id,
					    		:my_task => true },
					    		:format => 'js'
				    		task.reload.description.should == task_params[:description]
				    		JsonCompare.get_diff(JSON.parse(response.body), JSON.parse(task.to_json)).should be {}
			    		end

			    	end

		    	end

		    	context "when the format is json" do

                    before_all { @owner_id = @agent.id }

		    		it "should update itil_tasks" do
		    			put :update,
			    			params: { :it_task => (task_params = create_or_update_task_params(true)),
			    			"#{module_type}_id".to_sym => module_object.display_id,
				    		:id => task.id },
				    		:format => 'json'
			    		task.reload.description.should == task_params[:description]
			    		data = JSON.parse response.body
						data['success'].should be true
						data['item']["it_task"]["description"].should  == task_params[:description]
		    		end

					it 'should update task with planned attributes' do
						allow_any_instance_of(Itil::ItTasksController).to receive(:allowed_to_access?).and_return(true)
						start_date = Time.zone.now
						end_date = Time.zone.now + 3.days
						effort = "1h 30m"
						post :update, params: { it_task: {
										title: "task with planned attributes update #{module_type}",
										planned_start_date: start_date,
										planned_end_date: end_date,
										planned_effort: effort
						  }, "#{module_type}_id".to_sym => module_object.display_id, :id => task.id }, format: 'json'
					    assert_response 200
					    task = module_object.itil_tasks.find_by(title: "task with planned attributes update #{module_type}")
					    task.planned_start_date.to_i.should eql start_date.to_i
					    task.planned_end_date.to_i.should eql end_date.to_i
					    task.planned_effort.should eql effort
					end

          end

					context "when the format is nmobile" do
						it "should update itil_tasks" do
							put :update,
									params: { :it_task => (task_params = create_or_update_task_params(true)),
									"#{module_type}_id".to_sym => module_object.display_id,
									:id => module_object.display_id,
									:module => module_type.pluralize,
									:task_id => task.id },
									:format => 'nmobile'
							task.reload.description.should == task_params[:description]
							data = JSON.parse response.body
							data['success'].should be true
							data['item']["it_task"]["description"].should  == task_params[:description]
						end

						it "should return failure true, when update gives false" do
							task
							allow_any_instance_of(Itil::ItTask).to receive(:save!).and_return(false)
							errors = ActiveModel::Errors.new(Itil::ItTask.new)
				    		error_msg = 'Error in saving data'
				    		errors.add(:base, error_msg)
							allow_any_instance_of(Itil::ItTask).to receive(:errors).and_return(errors)
							put :update,
									params: { :it_task => (task_params = create_or_update_task_params(true)),
									"#{module_type}_id".to_sym => module_object.display_id,
									:id => module_object.display_id,
									:module => module_type.pluralize,
									:task_id => task.id },
									:format => 'nmobile'
							data = JSON.parse response.body
							data['success'].should be false
							data['errors'].should be_eql({'base' => [error_msg]})
						end

					end

		    end

		    describe "#destroy" do
		    	before(:each) do
		    		allow_any_instance_of(Itil::ItTasksController).to receive(:check_privilege).and_return(true)
		    		allow_any_instance_of(Itil::ItTasksController).to receive(:verify_manage_tasks).and_return(true)
		    	end

				context "when the format id js" do

			    	it "should destroy it task" do
			    		delete :destroy, params: { :module => module_type.pluralize, :task_id => task.id, :id => module_object.display_id }, :format => 'js'
			    		task.reload.deleted.should be true
			    		response.should render_template "itil/it_tasks/destroy"
			    	end

			    end

			    context "when the format is json" do

			    	it "should destroy it task" do
			    		delete :destroy, params: { "#{module_type}_id".to_sym => module_object.display_id, :id => task.id }, :format => 'json'
			    		task.reload.deleted.should be true
			    	end

			    	it "should not destroy it task" do
			    		allow_any_instance_of(Itil::ItTask).to receive(:save).and_return(false)
			    		delete :destroy, params: { "#{module_type}_id".to_sym => module_object.display_id, :id => task.id }, :format => 'json'
			    		expect(response).to be_successful
			    		data = JSON.parse(response.body)
			    		expect(data['failure']).to eq(true)
			    	end

			    end

			    context "when format is nmobile" do
			    	it "should destroy it task" do
			    		delete :destroy, params: { :module => module_type.pluralize, :task_id => task.id, :id => module_object.display_id }, :format => 'nmobile'
			    		task.reload.deleted.should be true
			    		expect(response).to be_successful
			    	end

			    	it "should not destroy it task" do
						allow_any_instance_of(Itil::ItTask).to receive(:save).and_return(false)
			    		delete :destroy, params: { :module => module_type.pluralize, :task_id => task.id, :id => module_object.display_id }, :format => 'nmobile'
			    		response.body.should be_eql({:success => false}.to_json)
			    	end
			    end

		    end

		    describe "#mark_as_completed" do

		    	context "when the task is completed" do

		    		before_all { @task_status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] }

		    		it "should open the task" do
		    			put :mark_as_completed, format: :json, params: { :module => module_type.pluralize, :id => task.id, "#{module_type}_id".to_sym => module_object.display_id }
		    			task.reload.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
		    		end

		    	end

		    	context "when the task is open" do

		    		it "should close the task" do
		    			task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
		    			put :mark_as_completed, format: :json, params: { :module => module_type.pluralize, :id => task.id, "#{module_type}_id".to_sym => module_object.display_id }
		    			task.reload.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
		    		end

		    	end

		    end

		    describe "#show" do

		    	context "when format is html" do

			    	it "should redirect_to home_index_path when task is empty" do
			    		get :show, params: { :id => module_object.display_id, :module => module_type.pluralize }
			    		response.should redirect_to home_index_path
			    	end

			    	it "should render view_task for task" do
			    		get :show, params: { "#{module_type}_id".to_sym => module_object.display_id,:id => task.id, :module => module_type.pluralize }
			    		response.body.should_not be_nil
			    	end

		    	end

		    	context "when format is json" do

		    		it "should show the task" do
		    			test_role = create_role(privilege_list: %w[manage_tickets view_changes edit_changes view_problems edit_problems view_releases edit_releases manage_ticket_tasks])
						primary_ws = Workspace.primary_workspace
						group = create_group(@account, workspace_id: primary_ws.display_id)
						ws_info = {
						  workspace_info: [
						    { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
						  ]
						}
						@agent = add_test_esm_agent(@account, ws_info)
						log_in(@agent)
			    		get :show, params: { "#{module_type}_id".to_sym => module_object.display_id,:id => task.id, :module => module_type.pluralize }, :format => 'json'
			    		JSON.parse(response.body)["it_task"]["description"].should == task.description
			    	end

		    	end

		    end

	        %W(open inprogress completed).each do |status|

			    describe "#my_tasks" do

			    	before_all do
			    		@tasks_count = 5
			    		@task_status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[status.to_sym]
			    		@owner_id = @agent.id
			    	end

			    	it "should render my #{status} tasks" do
			    		tasks
				    	get :my_tasks, params: { :task_type => status }
				    	response.should render_template "itil/it_tasks/_dialog_list"
				    end

			    end

		    end

		    describe "#get_task_agent" do

		    	context "when tasks owner is empty" do

			    	it "should get task agents" do
			    		post :get_task_agent, params: { :id => module_object.display_id, :task_id => task.id, :module => module_type.pluralize }
			    		@account.technicians.each do |agent|
				    		response.body.should =~ /#{Regexp.escape(ERB::Util.html_escape(agent.name))}/
				    	end
			    		response.should render_template "itil/integrations/_freshbooks_agent"
			    	end

			    end

			    context "when task's owner is not empty" do

			    	before_all { @owner_id = @agent.id }

			    	it "should get task owner" do
			    		post :get_task_agent, params: { :id => module_object.display_id, :task_id => task.id, :module => module_type.pluralize }
			    		response.body.should =~ /#{Regexp.escape(ERB::Util.html_escape(@agent.name))}/
			    		response.should render_template "itil/integrations/_freshbooks_agent"
			    	end

			    end

		    end
	    end

	end

    describe "#view_my_tasks" do
    	it "should open view_my_tasks dialog_index" do
	    	get :view_my_tasks
	    	response.should render_template "itil/it_tasks/_dialog_index"
	    end
    end


    describe "#group_agents for group id" do
			it "should get agent list" do
				group = create_group_with_agents(@account, {:agent_list => [@agent.id]})
				get :group_agents, params: { :id => group.id }
				response.body.should =~ /#{group.agent_groups[0].user.name}/
			end

			it "should not get agent list" do
				group = create_group_with_agents(@account, {:agent_list => [@agent.id]})
				get :group_agents, params: { id: nil }, as: :json
				expect(response.body.include?('Record Not Found')).to be true
			end

			it "should not have the observer in the agent list" do
				@account.add_feature(:agent_assignability)
				@account.reset_feature_from_cache_variable
				agent1 = add_test_agent(@account, role: @account.roles.agent_role.id)
				group = create_group_with_agents(@account, { agent_list: [@agent.id,agent1.id], observer_list: [agent1.id] })
				get :group_agents, params: { :id => group.id }
				response.body.should =~ /#{@agent.name}/
				response.body.should_not =~ /#{agent1.name}/
				@account.remove_feature(:agent_assignability)
				@account.reset_feature_from_cache_variable
			end
		end

		describe "Agent Deactivation" do

			before_all { @ticket = create_ticket }

			it 'should not fail task creation if assigning it to deactivated agent through native_mobile' do
				allow(@controller).to receive(:is_native_mobile?).and_return(true)
				user = add_test_agent(@account, role: @account.roles.agent_role.id)
				user.deleted = true
				user.save
				task_params = create_or_update_task_params(false, { owner_id: user.id, group_id: nil })
				post :create, params: { it_task: task_params, ticket_id: @ticket.display_id, module: "tickets" }, format: 'json'
				data = JSON.parse response.body
				data['failure'].should be nil
			end

			it 'should fail task creation if assigning it to deactivated agent' do
				user = add_test_agent(@account, role: @account.roles.agent_role.id)
				user.deleted = true
				user.save
				task_params = create_or_update_task_params(false,{owner_id: user.id, group_id: nil})
				post :create, params: { it_task: task_params, ticket_id: @ticket.display_id, module: "tickets" }, format: 'json'
				data = JSON.parse response.body
				data['failure'].should be true
				data['errors']['owner_id'][0].should be_eql 'Not a valid Agent ID'
			end

			it "Owner of task should be nil if task is reopen and assigned it to deactivated agent" do
				user = add_test_agent(@account, role: @account.roles.agent_role.id)
				task_params = create_or_update_task_params(false,{owner_id: user.id, group_id: nil, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]})
				post :create, params: { :it_task => task_params, :ticket_id => @ticket.display_id, :module => "tickets" }, :format => 'json'
				task = @account.itil_tasks.find_by(title: task_params[:title])
				#Now making task owner as deactive agent
				user.deleted = true
				user.save
				expect(task.owner_id).to be_eql(user.id)
				#Now reopening task
				task.reload
				task = Task::TaskActionService.call(item: task, task_params: {status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]}, parent_obj: @ticket, action: :update, skip_validation: true).item
				expect(task.owner_id).to be_eql(nil)
				user.destroy
			end

			it "should be allowed to update the completed task that assigned to deactivated agent" do
				user = add_test_agent(@account, role: @account.roles.agent_role.id)
				task_params = create_or_update_task_params(false,{owner_id: user.id, group_id: nil, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]})
				post :create, params: { :it_task => task_params, :ticket_id => @ticket.display_id, :module => "tickets" }, :format => 'json'
				task = @account.itil_tasks.find_by(title: task_params[:title])
				user.deleted = true
				user.save
				task.reload
				expect(task.owner.deactivated_name).to be_eql("#{task.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
				new_params = {title: "sample title", description: "sample description"}
				put :update, params: { :it_task => new_params, :id => task.id, :ticket_id => @ticket.display_id }, :format => 'json'
				task.reload
				expect(task.title).to be_eql(new_params[:title])
				expect(task.description).to be_eql(new_params[:description])
				expect(task.owner_id).to be_eql(user.id)
				expect(task.owner.deactivated_name).to be_eql("#{task.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
				user.destroy
			end

			it "Owner name of the task should be name with deactivated sign" do
				user = add_test_agent(@account, role: @account.roles.agent_role.id)
				task_params = create_or_update_task_params(false,{owner_id: user.id, group_id: nil, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]})
				post :create, params: { :it_task => task_params, :ticket_id => @ticket.display_id, :module => "tickets" }, :format => 'json'
				task = @account.itil_tasks.find_by(title: task_params[:title])
				user.deleted = true
				user.save
				task.reload
				expect(task.owner.deactivated_name).to be_eql("#{task.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
				user.destroy
			end

		end
	# Task custom fields
	context 'Ticket Task with Custom fields' do
	  	include FormFieldTestHelper

	  	def create_custom_fields
	  		delete_custom_fields
	    	[:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
	    	create_custom_field(:string, { column_name: 'cf_blob01' })
	    	create_custom_field(:text, { column_name: 'cf_blob02' })
	  	end

	  	def task_form_setup
	    	Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
	    	ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
	    	ticket_task_form.save!
	  	end

	  	def form
	    	Account.current.ticket_task_form
	  	end

	  	def field_class
	    	Itil::ItTaskFormField
	  	end

	  	before_all do
	  		Account.current.reload
	  		Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
	  		task_form_setup
	  	end

	  	before(:each) do
			allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
			allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
			allow_any_instance_of(Helpdesk::Ticket).to receive(:ticket_type_inclusion).and_return(true)
			allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
			create_custom_fields
			group = create_group(@account)
	  		@ticket = create_ticket({}, group)
	  	end

	  	after(:all) do
	  		delete_custom_fields
	  	end

	  	describe "#mark_as_completed for ticket" do
		    let(:module_object) { send("create_ticket", { owner_id: @agent.id}) }

	    	context "when the task with custom fields" do
				it "should close the task" do
					log_in(@agent)
					task = create_task(
		    			user_id: @agent.id,
		    			taskable_id: module_object.id,
		    			taskable_type: "Helpdesk::Ticket",
		    			title: Faker::Lorem.sentence,
		    			description: Faker::Lorem.paragraph,
		    			status: @task_status,
		    			workspace_id: Workspace.primary_workspace_display_id,
		    			owner_id: @agent.id)
	    			put :mark_as_completed, params: { module: 'tickets', id: task.id, format: :json, ticket_id: module_object.display_id }
	    			task.reload.status.should be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
	    		end
	    		it "should not close the task without mandatory field values" do
	    			log_in(@agent)
	    			task = create_task(
		    			user_id: @agent.id,
		    			taskable_id: module_object.id,
		    			taskable_type: "Helpdesk::Ticket",
		    			title: Faker::Lorem.sentence,
		    			description: Faker::Lorem.paragraph,
		    			status: @task_status,
		    			workspace_id: Workspace.primary_workspace_display_id,
		    			owner_id: @agent.id)
	    			reqd_field_name = Faker::Name.name.parameterize.underscore
  					create_custom_field(:text, { name: "cf_#{reqd_field_name}", column_name: 'cf_blob03', required: true, label: reqd_field_name })
	    			put :mark_as_completed, params: { module: 'tickets', id: task.id, format: :json, ticket_id: module_object.display_id }
	    			task.reload.status.should_not be_eql Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
	    		end
	    	end
	  	end

	  	it 'should create ticket task with correct ws id' do
			user = add_test_agent(@account, role: @account.roles.agent_role.id)
			post :create, params: { it_task: create_or_update_task_params(true, { owner_id: user.id, group_id: nil, workspace_id: Workspace.dropdown_choices_by_privilege.first[1].to_s}), module: 'tickets', ticket_id: @ticket.display_id }, format: 'json'
			task = @account.itil_tasks.find_by(taskable_id: @ticket.id)
			expect(task).not_to be_nil
		end

		it 'should not create ticket task with incorrect ws id' do

			post :create, params: { it_task: create_or_update_task_params(true, { workspace_id: "-1" }), module: 'tickets', ticket_id: @ticket.display_id }, format: 'json'
			task = @account.itil_tasks.find_by(taskable_id: @ticket.id)
			expect(task).to be_nil
		end

		it 'should create ticket task with custom fields' do
			user = add_test_agent(@account, role: @account.roles.agent_role.id)
	    	custom_fields = {
	    	  cf_custom_string: Faker::Name.name,
	    	  cf_custom_text: Faker::Lorem.paragraph,
	    	  cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
	    	  cf_custom_date_date: Time.zone.today.strftime('%d-%m-%Y'),
	    	  cf_custom_decimal: 99.99,
	    	  cf_custom_boolean: 1
	    	}
	    	post :create, params: { it_task: create_or_update_task_params(true).merge!(custom_field: custom_fields, owner_id: user.id, group_id: nil, workspace_id: Workspace.dropdown_choices_by_privilege.first[1].to_s), module: 'tickets', ticket_id: @ticket.display_id }, format: 'json'
	    	task = @account.itil_tasks.find_by(taskable_id: @ticket.id)
	    	expect(task.custom_fields['custom_string']).to eql(custom_fields[:cf_custom_string])
	    	expect(task.custom_fields['custom_text']).to eql(custom_fields[:cf_custom_text])
	    	expect(task.custom_fields['custom_bigint']).to eql(custom_fields[:cf_custom_bigint])
	    	expect(task.custom_fields['custom_date'].strftime("%d-%m-%Y")).to eql(custom_fields[:cf_custom_date_date])
	    	expect(task.custom_fields['custom_decimal'].to_f).to eql(custom_fields[:cf_custom_decimal])
	    	expect(task.custom_fields['custom_boolean']).to eql(custom_fields[:cf_custom_boolean].to_s.to_bool)
	  	end

  		it 'Should update ticket task with custom fields' do
			user = add_test_agent(@account, role: @account.roles.agent_role.id)
	    	task = create_task(
	    			user_id: @agent.id,
	    			taskable_id: @ticket.id,
	    			taskable_type: "Helpdesk::Ticket",
	    			title: Faker::Lorem.sentence,
	    			description: Faker::Lorem.paragraph,
	    			workspace_id: Workspace.primary_workspace_display_id,
	    			owner_id: @agent.id)
	    	edit_custom_fields = {
	      		cf_custom_string: Faker::Name.name,
	      		cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
	    	}
	    	put :update, params: { it_task: create_or_update_task_params(true, {custom_field: edit_custom_fields, owner_id: user.id, group_id: nil, workspace_id: Workspace.dropdown_choices_by_privilege.first[1].to_s}), module: 'tickets', ticket_id: @ticket.display_id, id: task.id }, format: 'json'
	    	task = @account.itil_tasks.find_by(taskable_id: @ticket.id)
	    	expect(task.custom_fields['custom_string']).to eql(edit_custom_fields[:cf_custom_string])
	    	expect(task.custom_fields['custom_bigint']).to eql(edit_custom_fields[:cf_custom_bigint])
	  	end

  		it 'Should throw required field validation error for custom_fields' do
	  		reqd_field_name = Faker::Name.name.parameterize.underscore
	  		create_custom_field(:text, { name: "cf_#{reqd_field_name}", column_name: 'cf_blob03', required: true, field_options: {required_for_create: true, required_for_closure: true}, label: reqd_field_name })
	  		custom_fields = {
	    	  cf_custom_string: Faker::Name.name,
	    	  cf_custom_text: Faker::Lorem.paragraph,
	    	  cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
	    	  cf_custom_date_date: Time.zone.today.strftime('%d-%m-%Y'),
	    	  cf_custom_decimal: 99.99,
	    	  cf_custom_boolean: 1
	    	}
	    	post :create, params: { it_task: create_or_update_task_params(true).merge!(custom_field: custom_fields), module: 'tickets', ticket_id: @ticket.display_id }, format: 'json'
	        error_response = JSON.parse(response.body)['errors']['mandatory_field'].join
	        expect(error_response).to eq(I18n.t('itil.it_tasks.mandatory_fields', field: reqd_field_name, count: 1))
	  	end
  	end

end
