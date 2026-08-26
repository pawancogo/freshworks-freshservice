require_relative '../../spec_helper'

describe Itil::ProblemsController do
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include GroupHelper
  include RolesHelper
  include SolutionsHelper
  include ConfigHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

    setup :activate_authlogic
    include EmailConfigsHelper

    before_all do
        @agent.problem_ui_preference = TicketConstants::CARD_VIEW
        @agent.save!(validate: false)
        Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
        @draft_folder_id = Solution::Folder.find_by(is_default: true, name: 'Drafts', account_id: @account.id)
    end

    let(:problem) { create_problem }

    let(:problems) { (0..(@problems_count || 1)).inject([]) { |result| result << create_problem } }

    let(:change) { create_change((@change_params||{})) }

    let(:changes) { (0..(@changes_count || 1)).inject([]) { |result| result << create_change } }

    let(:user) {add_test_agent(@account)}

    let(:department_1) {create_itil_department}

    let(:department_2) {create_itil_department}

    before do
      log_in(@agent)
      @account.reload
      create_primary_email_config(true) if @account.primary_email_config.blank?
    end

    describe "#index" do

        context "when format is html" do

            it "should go to the index page" do
                get :index
                expect(response).to be_successful_with_body(/New & My Open Problems/)
                response.should render_template "itil/problems/index"
            end

        end

        context "when format is js" do

            it "should go to the index page" do
                get :index, format: "js"
                expect(response).to be_successful_with_body(/New & My Open Problems/)
                response.should render_template "itil/problems/index"
            end

        end

        context "when format is json" do

            before_all { @problems_count = 5 }

            it "should return json for problems" do
                problem_ids = problems.map(&:id)
                get :index, format: "json"
                expect(response).to be_successful
                response_problem_ids = JSON.parse(response.body).map{|problem| problem["id"]}
                (problem_ids - response_problem_ids).should be_empty
            end

        end

        it "should not set random filters in cookies" do
          random_filter_name = "random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name"
          random_order_type = "random_order_type_random_order_type_random_order_type_random_order_type"
          random_order = "random_order_random_order_random_order_random_order_random_order"
          get :index, params: { filter_name: random_filter_name, wf_order_type: random_order_type, wf_order: random_order }
          cookies["problems_filter_name"].should_not eq(random_filter_name)
          cookies["problems_wf_order_type"].should_not eq(random_order_type)
          cookies["problems_wf_order"].should_not eq(random_order)
        end

        it "should set proper filters in cookies" do
          cookies.clear
          get :index
          cookies["problems_filter_name"].should eql("my_open")
          cookies["problems_wf_order_type"].should eql("desc")
          cookies["problems_wf_order"].should eql("created_at")
        end

        it "should set instance variable failed_item_hash on bulk action failure" do
            allow_any_instance_of(Itil::ProblemsController).to receive(:card_view?).and_return(true)
            problem = create_problem
            failed_item_hash_value = [{:error_heading => "Assign to members of the group",
                                    :failed_items => [problem]}]
            get :index, params: {}, session: nil, flash: { :bulk_failed_items_hash => {:invalid_agent_group_items => [problem.display_id]} }
            assigns(:failed_item_hash).should be_eql(failed_item_hash_value)
            problem.destroy
        end

        it_behaves_like 'index and assign APIs negative cases', module_name: :problem

        it 'should set filter constants when workspace is in multi workspace mode' do
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
            get :index, format: 'js', params: {}, session: nil, flash: { bulk_failed_items_hash: {invalid_agent_group_items: [problem.display_id]} }
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            filter_columns = assigns(:default_columns_filter_order)
            expect(filter_columns.include?(:workspace_id)).to be(true)
        end

        it 'should set filter constants when current account workload_management is enabled' do
            allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
            get :index, format: 'js', params: {}, session: nil, flash: { bulk_failed_items_hash: {invalid_agent_group_items: [problem.display_id]} }
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            filter_columns = assigns(:default_columns_filter_order)
            expect(filter_columns.include?(:planned_start_date)).to be(true)
            expect(filter_columns.include?(:planned_end_date)).to be(true)
        end

        context 'ember usecases' do

            it 'should go to the ember problem index page if ember feature is alone enabled (GA)' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :index
                response.body.should =~ %r{\/a\/problems\">redirected}
            end

            it 'should go to the ember problem index page if ember feature, toggle and agent pref is enabled' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :index
                response.body.should =~ %r{\/a\/problems\">redirected}
            end
        end
    end

    # Closure Rules

    describe "#closure_rules" do

        before_all do

            Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
        end

        let(:solution_article) do
          {title: Faker::Lorem.sentence(word_count: 4), description: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p>", art_type: "1", folder_id: @draft_folder_id}
        end

        it "should not close problem if problem doesnt have time entry" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            problem = create_problem
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:error]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "problem".humanize.downcase))
        ensure
            closure_rules&.destroy
        end

        it "should close problem if problem has time entry" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            problem = create_problem
            create_problem_time_entry({}, problem)
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:notice]).to be_eql("The problem has been updated.")
        ensure
            closure_rules&.destroy
        end

        it "should not close problem if associated tasks are not completed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_incompleted_tasks"]}}})
            problem = create_problem
            create_task({taskable_type:'Itil::Problem', taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: problem.display_id})
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:error]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "problem".humanize.downcase))
        ensure
            closure_rules&.destroy
        end

        describe 'Problem Closure Rule validaation tests' do
          before do
            @problem = create_problem
            @ticket = generate_itil_ticket(problem_id: @problem.id).ticket
            @ticket.deleted = true
            @ticket.save
          end

          after do
            @closure_rules&.destroy
          end

          [
            { rule: 'check_incident_closed_or_resolved'},
            { rule: 'check_incident_closed'}
          ].each do |test_case|
            it "FS-180880: should allow to close problem if associated incidents are trashed" do
              @closure_rules = create_problem_config({ config: { problem: { closed: [test_case[:rule]] } } })
              put :update, params: { itil_problem: { status: Itil::ProblemConstants::CLOSED }, id: @problem.display_id }
              assert_response(302)
            end
          end
        end

        it "should close problem if associated tasks are completed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_incompleted_tasks"]}}})
            problem = create_problem
            create_task({taskable_type: 'Itil::Problem', taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: problem.display_id})
            problem.reload
            problem.itil_tasks.each do |t|
                t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
                t.save
            end
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:notice]).to be_eql("The problem has been updated.")
        ensure
            closure_rules&.destroy
        end
        context "esm" do

            before(:each) do
              allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
            end

          it "should validate closure rules in esm enabled" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            allow_any_instance_of(Itil::ProblemsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Itil::ProblemsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Itil::ProblemsController).to receive(:accessible_workspace).and_return(true)
            allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
            ws = Workspace.primary_workspace
            incident = create_ticket(workspace_id: ws.display_id)
            ::Config.where({account_id: Account.current.id, workspace_id: ws.display_id}).destroy_all
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}, workspace_id: ws.display_id})
            post :create, params: { itil_problem: (problem_params(status: Itil::ProblemConstants::CLOSED, workspace_id: ws.display_id)), ticket_display_id: incident.display_id, redirect_to: helpdesk_ticket_path(incident, anchor: 'associations') }
            expect(flash[:no_fade_error]).to be_eql("<div class='prb-toaster'> #{(I18n.t(:'closure_rules.problem_errors.create_problem'))} </div>")
          end

          it "should validate closure rules in esm enabled workspace" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            allow_any_instance_of(Itil::ProblemsController).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(Itil::ProblemsController).to receive(:check_user_workspace).and_return(true)
            allow_any_instance_of(Itil::ProblemsController).to receive(:accessible_workspace).and_return(true)
            allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
            ws = Workspace.primary_workspace
            ws1 = create_workspaces({primary: false})
            incident = create_ticket(workspace_id: ws.display_id)
            ::Config.where({account_id: Account.current.id, workspace_id: ws.display_id}).destroy_all
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}, workspace_id: ws.display_id})
            post :create, params: { itil_problem: (problem_params(status: Itil::ProblemConstants::CLOSED, workspace_id: ws1.display_id)), ticket_display_id: incident.display_id, redirect_to: helpdesk_ticket_path(incident, anchor: 'associations') }
            response.status.should_not eql 404
          end

          it "should validate closure rules in esm disabled" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            incident = create_ticket
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}})
            post :create, params: { itil_problem: (problem_params(status: Itil::ProblemConstants::CLOSED)), ticket_display_id: incident.display_id, redirect_to: helpdesk_ticket_path(incident, anchor: 'associations') }
            expect(flash[:no_fade_error]).to be_eql("<div class='prb-toaster'> #{(I18n.t(:'closure_rules.problem_errors.create_problem'))} </div>")
          end

          it "should validate closure rules in esm disabled" do
            allow_any_instance_of(Account).to receive(:has_admin_tasks).and_return(true)

            incident = create_ticket
            create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}})
            post :create, params: { itil_problem: (problem_params(status: Itil::ProblemConstants::CLOSED)), ticket_display_id: incident.display_id, redirect_to: helpdesk_ticket_path(incident, anchor: 'associations') }
            expect(flash[:no_fade_error]).to be_eql("<div class='prb-toaster'> #{(I18n.t(:'closure_rules.problem_errors.create_problem'))} </div>")
          end
        end

        it "should not close problem if associated incidents are not closed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}})
            problem = create_problem
            map_itil_records(create_ticket, problem.id, :problem, :link)
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:error]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "problem".humanize.downcase))
        ensure
            closure_rules&.destroy
        end

        it "should not create closed problem if to-be associated incident is not closed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}})
            incident = create_ticket
            post :create, params: { itil_problem: problem_params(status: Itil::ProblemConstants::CLOSED), ticket_display_id: incident.display_id, redirect_to: helpdesk_ticket_path(incident, anchor: 'associations') }
            expect(flash[:no_fade_error]).to be_eql("<div class='prb-toaster'> #{(I18n.t(:'closure_rules.problem_errors.create_problem'))} </div>")
        ensure
            closure_rules&.destroy
        end

        it "should close problem if associated incidents are closed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_incident_closed_or_resolved"]}}})
            problem = create_problem
            incident = generate_itil_ticket(problem_id: problem.id).ticket
            incident[:status] = ::Ticket::TicketField::TicketStatus::CLOSED
            incident.save
            put :update, params: { itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:notice]).to be_eql("The problem has been updated.")
        ensure
            closure_rules&.destroy
        end

        it "should not close a problem if analysis is not completed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_analysis_completed"]}}})
            problem = create_problem
            put :update, params: {itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:error]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "problem".humanize.downcase))
        ensure
            closure_rules&.destroy
        end

        it "should close a problem if analysis is completed" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_analysis_completed"]}}})
            problem = create_problem
            generate_problem_cause(problem)
            generate_problem_impact(problem)
            generate_problem_symptoms(problem)
            problem.save
            put :update, params: {itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:notice]).to be_eql("The problem has been updated.")
        ensure
            closure_rules&.destroy
        end

        it "should not close a problem if workaround or solution is not added" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_workaround_or_solution_added"]}}})
            problem = create_problem
            put :update, params: {itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:error]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "problem".humanize.downcase))
        ensure
            closure_rules&.destroy
        end

        it "should close a problem if workaround or solution is added" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_workaround_or_solution_added"]}}})
            problem = create_problem
            post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
            problem.reload.solution.should be_an_instance_of(Solution::Article)
            problem.save
            put :update, params: {itil_problem: {status: Itil::ProblemConstants::CLOSED}, id: problem.display_id}
            expect(flash[:notice]).to be_eql("The problem has been updated.")
        ensure
            closure_rules&.destroy
        end

        it "should not create a problem if closure rules are not satisfied " do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            post :create, params: { itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
            @account.problems.find_by(subject: itil_problem_params[:subject]).should_not be_an_instance_of(Itil::Problem)
            expect(flash[:no_fade_error]).to be_eql("<div class='prb-toaster'> #{(I18n.t(:'closure_rules.problem_errors.create_problem'))} </div>")
        ensure
            closure_rules&.destroy
        end

        it "should create a problem if closure rules are satisfied " do
            closure_rules = create_problem_config({config: {problem: {closed: %w[check_problem_incompleted_tasks check_incident_closed_or_resolved]}}})
            post :create, params: { itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
            @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
        ensure
            closure_rules&.destroy
        end

        it "should not quick-assign status and close the problem if closures rules are not satisfied" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            problem = create_problem
            patch :quick_assign, params: {assign: "status", value: 3, id: problem.display_id}
            response.body.should include("\"success\":false")
        ensure
            closure_rules&.destroy
        end

        it "should quick-assign status and close the problem if closures rules are satisfied" do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            problem = create_problem
            create_problem_time_entry({}, problem)
            patch :quick_assign, params: {assign: "status", value: 3, id: problem.display_id}
            response.body.should include("\"success\":true")
        ensure
            closure_rules&.destroy
        end

        it 'when problem closure config does not validate for closed or resolved incidents' do
            closure_rules = create_problem_config({config: {problem: {closed: ["check_problem_time_tracker"]}}})
            incident = create_ticket
            post :create, params: { ticket_display_id: incident.display_id, itil_problem: problem_params(status: Itil::ProblemConstants::CLOSED), redirect_to: helpdesk_ticket_path(incident, anchor: 'associations')}
            expect(response).to(have_http_status(302))
        ensure
            closure_rules&.destroy
        end

        context 'should create a problem when closure rules are satisfied' do
            it "when problem_config is nil" do
                closure_rules = create_problem_config({ config: { problem: { closed: [] } } })
                incident = create_ticket
                post :create, params: { ticket_display_id: incident.display_id, itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
                @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
            ensure
                closure_rules&.destroy
            end

            it 'when config is check_incident_closed and associated ticket is closed' do
                closure_rules = create_problem_config({ config: { problem: { closed: ['check_incident_closed'] } } })
                incident = create_ticket(status: 5)
                post :create, params: { ticket_display_id: incident.display_id, itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
                @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
            ensure
                closure_rules&.destroy
            end

            it 'when we dont have any closure config rules' do
                incident = create_ticket(status: 5)
                post :create, params: { ticket_display_id: incident.display_id, itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
                @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
            end

            after(:each) { expect(flash[:notice]).to be_eql("The problem has been created.") }
        end
    end

    context "with access control" do
        before do
          @account.reload
          stub_access_control
        end
        include_context "itil common roles and items", module_name: :problem
        it_behaves_like "index", module_name: :problem
        it_behaves_like "show", module_name: :problem
        it_behaves_like "destroy", module_name: :problem
        it_behaves_like "bulk actions", module_name: :problem
        it_behaves_like "update", module_name: :problem, parameter: "problem_params"
    end

    describe "#new" do
        before do
            @account.reload
        end
        it "should go to the new problem page" do
            get :new
            expect(response).to be_successful_with_body(/Create a New Problem/)
            response.should render_template "itil/problems/new"
        end

        context 'ember usecases' do

            it 'should go to the ember new problem page if ember feature is alone enabled (GA)' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :new
                response.body.should =~ %r{a/problems/new\">redirected}
            end

            it 'should go to the ember new problem page if ember feature, toggle and agent pref is enabled' do
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :new
                response.body.should =~ %r{a/problems/new\">redirected}
            end
        end
    end

    describe "#create" do
        before do
            @account.reload
        end

        it "should create a new Problem" do
            post :create, params: { :itil_problem => (itil_problem_params = problem_params) }
            @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
        end

        it "should create a new problem and attach it to a ticket" do
            ticket = create_ticket(:ticket_type => "Incident", :subject => Faker::Lorem.words(number: 2).join(" "))
            post :create, params: { ticket_display_id: ticket.display_id,
                itil_problem: problem_params(:email => @agent.email, :subject => ticket.subject)}
            # response.should redirect_to "itil/problems/#{problem.display_id}"
            ticket.reload.problems_attribute_for_getter.should_not eql nil
        end

        it "should create a new problem with department as user's first department when department is not set" do
            department_1.department_users.create(:user_id => user.id)
            post :create, params: { :itil_problem => problem_params(:email => user.email) }
            problem = @account.problems.find_by(requester_id: user.id)
            problem.department_id.should eql department_1.id
        end

        it "should associate a problem to a department set by a user" do
            post :create, params: { :itil_problem => problem_params(:email => user.email, :department_id => department_2.id) }
            problem = @account.problems.find_by(department_id: department_2.id)
            problem.should_not eql nil
        end

        it "should create with planned attributes" do
            start_date = DateTime.now
            end_date = DateTime.now + 3.days
            effort = 3
            post :create, params: { itil_problem: { subject: "Create with planned#{start_date.to_i}", email: user.email, status: 2, priority: 1, planned_start_date: start_date, planned_end_date: end_date, planned_effort: effort } }
            problem = @account.problems.find_by(subject: "Create with planned#{start_date.to_i}")
            problem.planned_start_date.to_i.should eql start_date.to_i
            problem.planned_end_date.to_i.should eql end_date.to_i
            problem.planned_effort.should eql "3h"
        end

        it 'should not redirect to an invalid ticket' do
            post :create, params: { ticket_display_id: 'abc', itil_problem: (itil_problem_params = problem_params(status: Itil::ProblemConstants::CLOSED)) }
            expect(response).to(have_http_status(302))
            @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
        end
    end

    describe "#show" do
        before do
            @account.reload
        end

        it "should load a problem from index" do
            get :show, params: { :id => problem.display_id }
            response.body.should =~ /#{problem.description_html}/
            response.should render_template "itil/problems/show"
        end

        it "should load problem before nullifcation of email config destroy" do
            email_config = create_email_config
            problem.email_config_id = email_config.id
            problem.save
            email_config.destroy
            get :show, params: { id: problem.display_id }
            response.status.should eql 200
            problem.reload.email_config_id.should eql email_config.id
        end

        context 'ember usecases' do

            it 'should go to the ember problem show page if ember feature is alone enabled (GA)' do
                problem = create_problem
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :show, params: { id: problem.display_id }
                response.body.should =~ %r{a/problems/#{problem.display_id}\">redirected}
            end

            it 'should go to the ember problem show page if ember feature, toggle and agent pref is enabled' do
                problem = create_problem
                request.cookies['_itildesk_session'] = true # added this to mock as web request
                get :show, params: { id: problem.display_id }
                response.body.should =~ %r{a/problems/#{problem.display_id}\">redirected}
            end
        end
    end

    describe "#edit" do
        before do
            @account.reload
        end

        it "should render edit template" do
            get :edit, params: { :id => problem.display_id }
            response.body.should =~ /redirected/
            response.body.should =~ /itil\/problems\/#{problem.display_id}/
        end

        it "get solution category" do
            get :solution_categories, format: :json
            expect(response).to be_successful
        end

        it 'get solution categories when solution folders is empty' do
            allow_any_instance_of(Solution::Category).to(receive(:folders_managed_by_agent_groups)).and_return([])
            get :solution_categories, format: :json
            expect(parsed_response).to(be_empty)
        end
    end

    describe "#update" do
        before do
            @account.reload
        end
        it "should update a problem" do
            put :update, params: { :id => problem.display_id, :itil_problem => (itil_problem_params = problem_params) }
            @account.problems.find_by(subject: itil_problem_params[:subject]).should be_an_instance_of(Itil::Problem)
        end

        it "should update the department" do
            put :update, params: { :id => problem.display_id, :itil_problem => problem_params(:department_id => department_1.id) }
            problem.reload
            problem.department_id.should eql department_1.id
        end

        it "should update planned attributes" do
            start_date = DateTime.now
            end_date = DateTime.now + 3.days
            effort = "3h 30m"
            put :update, params: { id: problem.display_id, itil_problem: { planned_start_date: start_date,
            planned_end_date: end_date, planned_effort: effort } }
            problem.reload
            problem.planned_start_date.to_i.should eql start_date.to_i
            problem.planned_end_date.to_i.should eql end_date.to_i
            problem.planned_effort.should eql "3h 30m"
        end

    end

    describe "#destroy" do
        before do
            @account.reload
        end
        it "should delete a problem" do
            delete :destroy, params: { :id => problem.display_id }
            @account.problems.find_by(display_id: problem.display_id).deleted.should be_truthy
        end

    end

    describe "#view_tab" do
        before do
            @account.reload
        end

        it "should list the associated notes" do
            notes =[]
            5.times do |n|
                note_params = {
                    to_emails: [Faker::Internet.email],
                    body: Faker::Lorem.paragraph,
                    notable_type: 'Itil::Problem',
                    notable_id: "#{problem.id}"
                }
                note = create_itil_note(note_params)
                notes << note
            end
            problem.reload
            get :view_tab, params: {tab_type: "notes", id: problem.display_id}
            response.should render_template "itil/shared/tabs/_view_notes"
            notes.each { |note| response.body.should =~ /#{note.body}/ }
        end

        it "should list the associated incidents" do
            linked_incidents = (0..5).each_with_object([]) do |_, arr|
                ticket = create_ticket
                map_itil_records(ticket, problem.id, :problem, :link)
                arr << ticket
            end
            get :view_tab, params: {:tab_type => "incidents", :id => problem.display_id}
            response.should render_template "itil/shared/tabs/_view_incidents"
            linked_incidents.each { |t| response.body.should =~ /#{t.subject}/ }
        end

        it "should list the associated CIs" do
            5.times do
                ci = create_config_item
                create_cmdb_request(item: ci, requestable: problem)
            end
            get :view_tab, params: {tab_type: "ci", id: problem.display_id}
            response.should render_template "itil/shared/tabs/_view_ci"
            problem.config_items.each { |ci| response.body.should =~ /#{ci.name}/ }
        end

        it "should load the activities on the problem" do
          allow_any_instance_of(Account).to receive(:problem_activities_to_central?).and_return(false)
            get :view_tab, params: {tab_type: "activity", id: problem.display_id}
            response.should render_template "itil/shared/tabs/_view_activity"
            problem.activities.each do |activity|
                desc = I18n.t activity.short_descr
                date_time = formated_date(activity.created_at,{
                    :format => :short_day_with_time,
                    :include_year => true})
                desc = desc.gsub /{{\w+}}/,""
                response.body.should =~ /#{desc.strip}/
                response.body.should =~ /#{date_time}/
            end
        end

        it "should load the activities on the problem from hypertrail" do
            allow_any_instance_of(Itil::ProblemsController).to receive(:load_activities).and_return([])
            NewFeature.clear(:problem_activities)
            NewFeature.set_id(:problem_activities, -1)
            get :view_tab, params: {tab_type: "activity", id: problem.display_id}
            expect(response).to be_successful
        end

    end

    describe "#load_detach" do
        before do
            @account.reload
        end

        it "should show change linked to a problem to detach" do
            problem.update(change_id: change.id)
            get :load_detach, params: { id: problem.display_id, type: "change", module_id: change.display_id }
            response.should render_template "itil/shared/_detach_module"
            response.body.should =~ /#{change.subject}/
        end

        it "should show incident linked to a problem to detach" do
            ticket = create_ticket
            map_itil_records(ticket, problem.id, :problem, :link)
            get :load_detach, params: { id: problem.display_id, type: "incident", module_id: ticket.display_id }
            response.should render_template "itil/shared/_detach_module"
            response.body.should =~ /#{ticket.subject}/
        end

    end

    describe "#list_incidents" do

        before do
            @account.reload
        end

        it "should list the incidents that are not linked to any problems" do
            get :list_incidents, params: { :id => problem.id }
            response.should render_template "itil/shared/_link_module"
        end

    end

    describe "#link_incident" do
        before do
            @account.reload
        end

        it "should link an incident to a problem" do
            incident = create_ticket
            put :link_incident, params: {id: problem.display_id, itil_item: [incident.id], multiple: "true", mod: 'incident'}
            incident.reload
            incident.problems_attribute_for_getter.should eql problem.id
            response.should  redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

        it "should link multiple incidents to a problem" do
            incidents = (0..5).inject([]) { |result| result <<  create_ticket }
            put :link_incident, params: {id: problem.display_id, itil_item: incidents.map(&:id), multiple: "true", mod: 'incident'}
            problem_incidents = problem.list_incidents
            incidents.each { |incident| problem_incidents.should include(incident) }
            response.should redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

    end

    describe "#unlink_incident" do
        before do
            @account.reload
        end
        it "should unlink an incident from a problem" do
            incident = generate_itil_ticket(:problem_id => problem.id).ticket
            put :unlink_incident, params: {id: problem.display_id, module_id: [incident.id], multiple: "true",  type: 'incident'}
            problem.list_incidents.size.should eql 0
            response.should  redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

        it "should unlink multiple incidents from a problem" do
            incidents = (0..5).inject([]) { |result| result << generate_itil_ticket(problem_id: problem).ticket }
            put :unlink_incident, params: {id: problem.display_id, module_id: incidents.map(&:id), multiple: "true", type: 'incident'}
            problem.list_incidents.size.should eql 0
            response.should  redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

    end

    describe "#list_changes" do
        before do
          @account.reload
        end
        before_all { @changes_count = 5 }

        it "should list the changes that are not linked to any problem" do
            get :list_changes, params: {id: problem.display_id}
            response.should render_template 'itil/shared/_link_module'
        end

        it "should not list the changes for restricted user" do
           primary_workspace = Workspace.primary_workspace
           test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems view_tickets view_releases])
           ws_info = {
             workspace_info: [
               { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
             ]
           }
           agent = add_test_esm_agent(@account, ws_info)
           log_in(agent)
           get :list_changes, params: {id: problem.display_id}
           response.body.should =~ /You are not allowed to access this page!/
        end

        it 'should list the changes when itil_multi_association is true' do
            allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
            get :list_changes, params: { id: problem.display_id }

            response.should render_template 'itil/shared/_link_module'
            multiple_val = Nokogiri::HTML(response.body).at_css('input#multiple')['value']
            expect(multiple_val).to(eql('true'))
        end
    end

    describe "#link_incident" do
        before do
            @account.reload
        end
        it "should link a change to a problem" do
            put :link_change, params: {id: problem.display_id, itil_item: change.id, multiple: 'true', mod: 'change'}
            change.list_problems.first.id.should eql problem.id
            response.should  redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

    end

    describe "#unlink_change" do
        before do
            @account.reload
        end
        it "should unlink a change from a problem" do
            problem.update(change_id: change.display_id)
            put :unlink_change, params: {id: problem.display_id, type: 'change', module_id: change.id}
            change.list_problems.size.should eql 0
            response.should  redirect_to "/itil/problems/#{problem.display_id}#associations"
        end

    end

    it_behaves_like 'itil_notifications', module_name: :problem

    describe "" do
        before do
            @account.reload
        end
        before_all { @problems_count = 5 }

        it "should assign a problem to agent" do
            put :assign, params: {ids: [problem.display_id], owner_id: @agent.id, :id => 'multiple'}
            notice = I18n.t('item_noun',:module =>  "problem" ,:count => 1)
            problem.reload.owner_id.should eql @agent.id
            response.should redirect_to itil_problem_path(problem)
            flash[:notice].should =~ /#{notice}/
        end

        it "should assign multiple problems to agent" do
            @request.env['HTTP_REFERER'] = root_url
            put :assign, params: {ids: problems.map(&:display_id), id: "multiple", owner_id: @agent.id}
            notice = I18n.t('item_noun',:module =>  "problem" ,:count => problems.size )
            problems.each { |problem| problem.reload.owner_id.should eql @agent.id }
            response.should redirect_to root_url
            flash[:notice].should =~ /#{notice}/
        end

        it 'should assign a problem to the current user when owner id is nil' do
            put :assign, params: { ids: [problem.display_id], id: 'multiple' }
            problem.reload.owner_id.should eql current_user.id
            response.should redirect_to itil_problem_path(problem)
        end

        it 'should not assign a problem to the current user wlm is enabled' do
            @test_group1 = create_group(@account, { name: "Spec Testing Grp Helper", agent_list: "#{@agent.id}", observer_list: "#{@agent.id}" })
            new_problem = create_problem({}, @test_group1)

            put :assign, params: { ids: [new_problem.display_id], owner_id: @agent.id, id: 'multiple', wlm: true }
            expect(parsed_response.include?('errors')).to be(true)
            expect(parsed_response['errors'].first['ids']).to(eql([new_problem.display_id]))
        end
    end

    describe "#quick_assign" do
        before do
            @account.reload
        end
      it "should quick_assign a problem's status" do
            patch :quick_assign, params: { assign: "status", value: "2", id: problem.display_id}
            @account.problems.find_by(display_id: problem.display_id).status.should eql 2
        end

        it "should quick_assign a problem's priority" do
            patch :quick_assign, params: { assign: "priority", value: "3", id: problem.display_id}
            @account.problems.find_by(display_id: problem.display_id).priority.should eql 3
        end

        it "should quick_assign a problem's field with value as nil" do
            put :quick_assign, params: { assign: 'priority', id: problem.display_id }
            @account.problems.find_by(display_id: problem.display_id).priority.should(eql(1))
        end

        it "should not assign a problem's agent and it should remain the same" do
            problem_owner = problem.owner_id
            put :quick_assign, params: { assign: 'agent', id: problem.display_id, value: @agent.id }
            @account.problems.find_by(display_id: problem.display_id).owner_id.should(eql(problem_owner))
        end

        after(:each) { response.body.should be_eql({:success => true}.to_json) }

    end

    describe "#quick_assign for negative_case" do
        before do
            @account.reload
        end
        it "should quick_assign a problem's field which is not supported" do
            put :quick_assign, params: { assign: "dummy_field", value: "_", id: problem.display_id}
            response.body.should be_eql({:success => false}.to_json)
        end

    end

    describe "#problem_summary" do
        before do
            @account.reload
        end
        it "should show problem summary for a change" do
            get :problem_summary, params: { :id => problem.display_id }
            response.should render_template "itil/shared/_update_itil_modules"
            response.body.should =~ /#{problem.problem_status.name}/
        end

    end

    describe "#close" do
        before do
            @account.reload
        end
        it "should close a open Problem" do
            post :close, params: {id: problem.display_id}
            flash[:notice].should =~ /#{I18n.t("itil.problem.close_notice.problem_has_been_closed")}/
            response.should redirect_to itil_problems_path
            problem.reload.status.should eql 3
        end

    end

    describe "#known_error" do
        before do
            @account.reload
        end
        it "should mark a problem as known error" do
            post :known_error, params: {value: "true", id: problem.display_id}
            response.body.should eql "success"
            problem.reload.known_error.should eql true
        end

    end

    describe "#assign_to_agent" do
        before do
            @account.reload
        end
        it "should load 'Assign to Agent' partial" do
            get :assign_to_agent
            response.should render_template "itil/problems/_assign_agent"
        end

    end

    describe "#pick_problems" do
        before do
            @account.reload
        end
        it "should pick a problem and assign it to the current user" do
            @request.env['HTTP_REFERER'] = root_url
            # we strip out all the {{data}}
            notice = I18n.t("itil.problem.flash.assigned_to_you").gsub /\%{\w+}/,""
            put :pick_problems, params: { ids: [problem.display_id], id: "multiple"}
            response.should redirect_to root_url
            flash[:notice].should =~ /#{notice}/
            problem.reload.owner_id.should eql @agent.id
        end

        it_behaves_like 'pick items from PCR', module_name: :problem
    end

    describe "#create_resolution" do

        context "it should create resolution" do
            before do
                @account.reload
            end
            let(:solution_article) { {
                title: Faker::Lorem.sentence(word_count: 4),
                description: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p>",
                art_type: "1",
                folder_id: @draft_folder_id } }

            it "should create a new solution to a problem" do
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                problem.reload.solution.should be_an_instance_of(Solution::Article)
            end

            it "should create a new workaround to a problem" do
                solution_article[:art_type] = 2
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                problem.reload.workaround.should be_an_instance_of(Solution::Article)
            end

            after(:each) { response.should render_template "itil/problems/resolution/_create_resolution" }
        end

        context "it should not create resolution by using stub to check else condition " do
            before do
                @account.reload
            end
            let(:solution_article) { {
                title: Faker::Lorem.sentence(word_count: 4),
                description: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p>",
                art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
                folder_id: @draft_folder_id } }
                #for folder id
                #@test_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
                #@test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,:category_id => @test_category.id } )

            it "should not create a new solution to a problem" do
                allow_any_instance_of(Itil::ProblemArticle).to receive(:save).and_return(false)
                solution_article[:art_type] = Solution::Constants::TYPE_KEYS_BY_TOKEN[:workaround]
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                response.body.should =~ /false/
            end
        end

        context "it should not create resolution" do
            before do
                @account.reload
            end
            let(:solution_article) { {
                title: Faker::Lorem.characters(number: 2),
                description: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p>",
                art_type: "1",
                folder_id: @draft_folder_id } }

            it "should not create a new solution to a problem" do
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                response.body.should =~ /false/
                problem.reload.workaround.should_not be_an_instance_of(Solution::Article)
            end

            it "should not create a new solution to a problem when there is an existing solution" do
                allow_any_instance_of(Itil::Problem).to(receive(:resolution_exists?)).and_return(true)
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                response.body.should be_blank
            end
        end

        context "it should not create resolution because of long title" do
            before do
                @account.reload
            end
            let(:solution_article) { {
                title: Faker::Lorem.characters(number: 270),
                description: "<p>#{Faker::Lorem.sentence(word_count: 10)}</p>",
                art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[:permanent],
                folder_id: @draft_folder_id } }

            it "should create a new solution to a problem" do
                post :create_resolution, params: { solution_article: solution_article, id: problem.display_id }
                response.body.should =~ /false/
                problem.reload.workaround.should_not be_an_instance_of(Solution::Article)
            end
        end

    end

    describe "#unlink_resolution" do
        context "it should unlink problem/workaround" do
            before :each do
              @account.reload
                solution = create_article(:title => Faker::Lorem.sentence(word_count: 4), :description => Faker::Lorem.sentence(word_count: 10),
                    :folder_id => 1, :user_id => @agent.id, :art_type => 2)
                @problem_article = problem.problem_articles.build(article_id: solution.id, account_id: @account.id)
                @problem_article.save
            end

            it "should unlink a workaround from a problem" do
                delete :unlink_resolution,  params: {problem_article_id: @problem_article.id, id: problem.display_id}
                problem.reload.workaround.should eql nil
            end

            it "should unlink a solution from a problem" do
                delete :unlink_resolution,  params: {problem_article_id: @problem_article.id, id: problem.display_id}
                problem.reload.solution.should eql nil
            end

            after(:each) { response.should render_template "itil/problems/resolution/_destroy_resolution" }
        end

        context "it should not unlink problem/workaround" do

            before :each do
              @account.reload
                solution = create_article(:title => Faker::Lorem.sentence(word_count: 4), :description => Faker::Lorem.sentence(word_count: 10),
                    :folder_id => 1, :user_id => @agent.id, :art_type => 2)
                @problem_article = problem.problem_articles.build(article_id: solution.id, account_id: @account.id)
                @problem_article.save
            end

            it "should not unlink a workaround from a problem" do
                allow_any_instance_of(Itil::ProblemArticle).to receive(:destroy).and_return(false)
                delete :unlink_resolution,  params: {problem_article_id: @problem_article.id, id: problem.display_id}
                problem.reload.workaround.should_not eql nil
                response.body.should =~ /false/
            end
        end

    end

    describe "#new_problem" do
        before do
            @account.reload
        end
        it "should show 'Create & Link a problem to this ticket'" do
            ticket = create_ticket
            get :new_problem, params: { id: ticket.display_id, redirect_to: helpdesk_ticket_path(ticket) }
            response.should render_template "itil/problems/_new_problem"
            response.body.should =~ /#{ticket.subject}/
        end

    end

    describe "#attach_ci" do
        before do
            @account.reload
        end
        it "should attach CI to a problem" do
            cis = (0..3).inject([]){ |result| result << create_config_item }
            xhr :put, :attach_ci, { itil_problem: {
                cmdb_requests_attributes: {
                    item_ids: (cis.map(&:id)).join(",")
                } }, id: problem.display_id }
            expect(response).to be_successful
            response.should render_template "itil/shared/_attach_ci"
            problem.cmdb_requests.size.should eql cis.size
            cmdb_request_ci_ids = problem.cmdb_requests.map(&:item_id)
            cis.each {|ci| cmdb_request_ci_ids.should include ci.id }
        end

    end

    describe "#full_paginate" do
        before do
            @account.reload
        end
        before_all { @problems_count = 50 }

        it "should do full paginate" do
            problems
            get :full_paginate, params: { page: "1" }
            expect(response).to be_successful
            response.should render_template "itil/problems/full_paginate"
            response.body.should =~ /span class='current'.*1.*span/
            response.body.should =~ /a href='\/itil\/problems\?page=2' rel='next'.*2/
            response.body.should =~ /a href='\/itil\/problems\?page=2' class='next_page' rel='next' title=Next/
        end
    end

    describe "default_category" do

        before do
          @account.reload
            @cat_name = Faker::Lorem.characters(number: 30)
            @sub_cat_name = Faker::Lorem.characters(number: 30)
            @item_cat_name = Faker::Lorem.characters(number: 30)
        end

        it "create" do
            itil_problem_params = problem_params
            itil_problem_params.merge!({:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name })
            post :create, params: { :itil_problem => itil_problem_params }
            @prob = @account.problems.find_by(subject: itil_problem_params[:subject])
        end

        it "update" do
            put :update, params: { :id => problem.display_id, :itil_problem => {:category => @cat_name, :sub_category => @sub_cat_name, :item_category => @item_cat_name} }
            @prob = @account.problems.find(problem.id)
        end

        after(:each) do
            @prob.category.should be_eql(@cat_name)
            @prob.sub_category.should be_eql(@sub_cat_name)
            @prob.item_category.should be_eql(@item_cat_name)
        end
    end

    describe "Detach asset from problem" do
      before do
        @account.reload
      end
      it "Should detach asset from a problem" do
          cis = []
          3.times do
            ci = create_config_item
            cis << ci
          end

          xhr :put, :attach_ci, { itil_problem: {
            cmdb_requests_attributes: {
              item_ids: (cis.map(&:id)).join(",")
            } },
            id: problem.display_id }
          problem.cmdb_requests.size.should eql cis.size
          cmdb_request_ci_ids = problem.cmdb_requests.map(&:item_id)
          cmdb_req_asset_ids = problem.config_items.map(&:display_id)

          length = cmdb_req_asset_ids.length

          assetids = cmdb_req_asset_ids[0..length-2]
          remaining_assets = cmdb_req_asset_ids[length-1..length]

          xhr :put, :detach_ci,
                    { itil_problem: {
                      asset_ids: assetids
                    },
                    id: problem.display_id, format: :json }
          response.body.should be_eql({success: true}.to_json)
          # verifying the output
          @problem = @account.problems.find_by(display_id: problem.display_id)
          @problem.cmdb_requests.size.should eql remaining_assets.length
          remaining_assets = @problem.cmdb_requests.map(&:item_id)

          xhr :put, :detach_ci,
                    { itil_problem: {
                      asset_ids: []
                    },
                    id: problem.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)

          xhr :put, :detach_ci,
                    { itil_problem: {
                      asset: []
                    },
                    id: problem.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "asset_ids are mandatory for detach_ci"}}.to_json)

          invalid_asset = [assetids[-1]+100, assetids[-1]+200]
          xhr :put, :detach_ci,
                    { itil_problem: {
                      asset_ids: invalid_asset
                    },
                    id: problem.display_id, format: :json }
          response.body.should be_eql({:errors => {:error => "Invalid asset ids: '#{invalid_asset.join(',')}'"}}.to_json)
      end
  end

    describe "Model rspec for problem" do
        before do
            @account.reload
          problem =  @account.problems.new(
              FactoryBot.attributes_for(
                :itil_problem,
                :requester_id => @agent.id,
                :subject => Faker::Lorem.sentence
              )
            )
          problem.save
        end

        it "should render esv2_json " do
            problem = @account.problems.last
            prob = {}
            prob = problem.to_esv2_json
            prob.should =~ /#{problem[:subject]}/
            prob.should include problem[:display_id].to_s
        end

        it "view_privilege" do
            problem = @account.problems.last
            allow_any_instance_of(User).to receive(:view_problems).and_return(false)
            problem.view_privilege_key.should be_eql :view_problems
        end

        it "edit_privilege" do
            problem = @account.problems.last
            allow_any_instance_of(User).to receive(:edit_problems).and_return(false)
            problem.edit_privilege_key.should be_eql :edit_problems
        end

        it "problem drop" do
            problem = @account.problems.last
            allow_any_instance_of(Itil::Problem).to receive(:incident).and_return([])
            allow_any_instance_of(Itil::Problem).to receive(:attachments).and_return([])
            problem_drop = problem.to_liquid
            problem_drop.impact.should be_eql(Itil::ProblemConstants.translate_impact_name(problem.impact))
            problem_drop.subject.should_not be_nil
            problem_drop.dueby.should_not be_nil
            problem_drop.url.should_not be_nil
            problem_drop.incident.should be_empty
            problem_drop.attachments.should be_empty
            problem_drop.solution.should be_nil
            problem_drop.workaround.should be_nil
            problem_drop.last_note.should be_nil
        end

    end

    context "Cases for observer mode" do
        before do
          @account.reload
          @test_group1 = create_group(@account, {:name => "Spec Testing Grp Helper",agent_list: "#{@agent.id}",observer_list: "#{@agent.id}"})
          @test_group2 = create_group(@account, {:name => "Spec Testing Grp Helper1"})

          @account.add_feature(:agent_assignability)
          @account.reset_feature_from_cache_variable
        end

        after(:each) do
          @account.remove_feature(:agent_assignability)
          @account.reset_feature_from_cache_variable
        end

        it "should assign the responder as nil invalid group agent combo is given" do
          agent1 = add_test_agent(@account)
          user1 = add_new_user(@account)
          problem = create_problem({owner_id: agent1.id },@group)
          problem.owner_id.should be_nil
        end

        it "shoud throw error when invalid agent group combo is tried in pickup of problems" do
            problem = create_problem({},@test_group1)
            put :pick_problems, params: { ids: [problem.display_id], id: "multiple"}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned to you./
        end

        it "shoud throw error when invalid agent group combo is tried in assign of problems" do
            problem = create_problem({},@test_group1)
            put :assign, params: {ids: [problem.display_id], owner_id: @agent.id, :id => 'multiple'}
            flash[:bulk_failed_items_hash][:invalid_agent_group_items].should eql([problem.display_id])
            flash[:no_fade_error].should =~ /could not be assigned./
        end
    end

    context "associating mutiple changes to a problem" do

        before do
            @account.reload
        end

        before(:each) do
            allow_any_instance_of(Account).to receive(:ember_problem?).and_return(true)
        end

        it 'test_associate_multiple_changes_to_a_existing_problem' do
            change_ids = changes.map(&:id)
            put :link_change, params: { filter_string: 'changes_for_problems', multiple: 'true' , mod: 'change' , itil_item: change_ids, id: problem.display_id }
            problem.reload
            expect(problem.changes_attribute_for_getter.sort).to eq(change_ids.sort)
            assert_response(302)
        end

        it 'test_associate_invalid_change_to_a_problem' do
            change_id = 123452
            put :link_change, params: { filter_string: 'changes_for_problems', multiple: 'true' , mod: 'change' , itil_item: [change_id], id: problem.display_id }
            problem.reload
            expect(problem.changes_attribute_for_getter.filter { |id| id == change_id }.empty?).to be(true)
            assert_response(302)
        end

        it 'test_unlink_already_associated_change_from_existing_problem' do
            change_id = changes.map(&:id).first
            map_itil_records(problem, change_id, :change, :link)
            expect(problem.changes_attribute_for_getter.filter { |id| id == change_id }.count).to be(1)
            put :unlink_change, params: {id: problem.display_id, type: 'change', module_id: change_id}
            expect(problem.changes_attribute_for_getter.filter { |id| id == change_id }.count).to be(0)
            assert_response(302)
        end

        it 'test_link_duplicate_associated_change_to_existing_problem' do
            change_id = changes.map(&:id).first
            map_itil_records(problem, change_id, :change, :link)
            put :link_change, params: { filter_string: 'changes_for_problems', multiple: 'true' , mod: 'change' , itil_item: [change_id], id: problem.display_id }
            expect(problem.changes_attribute_for_getter.filter { |id| id == change_id  }.count).to be(1)
            assert_response(302)
        end

        it 'test_link_multiple_incidents_to_existing_problem' do
            incident_ids = []
            3.times do
                ticket = create_ticket
                incident_ids << ticket.id
            end
            put :link_incident, params: { filter_string: 'incidents_for_problem', multiple: 'true' , mod: 'incident' , itil_item: incident_ids, id: problem.display_id }
            expect(problem.incidents_attribute_for_getter.sort).to eq(incident_ids.sort)
        end

        it 'test_link_duplicate_incident_to_a_problem' do
            ticket = create_ticket
            map_itil_records(problem, ticket.id, :ticket, :link)
            put :link_incident, params: { filter_string: 'incidents_for_problem', multiple: 'true' , mod: 'incident' , itil_item: [ticket.id], id: problem.display_id }
            expect(problem.incidents_attribute_for_getter.filter { |id| id == ticket.id  }.count).to be(1)
        end

        it 'test_link_invalid_incident_to_a_problem' do
            incident_id = 123456
            put :link_incident, params: { filter_string: 'incidents_for_problem', multiple: 'true' , mod: 'incident' , itil_item: [incident_id], id: problem.display_id }
            expect(problem.incidents_attribute_for_getter.filter { |id| id == incident_id  }.count).to be(0)
        end

        it 'test_unlink_already_linked_incident_to_existing_problem' do
            ticket = create_ticket
            map_itil_records(problem, ticket.id, :ticket, :link)
            expect(problem.incidents_attribute_for_getter.filter { |id| id == ticket.id }.count).to be(1)
            put :unlink_incident, params: { type: 'incident' , module_id: ticket.id , id: problem.display_id }
            expect(problem.incidents_attribute_for_getter.filter { |id| id == ticket.id }.count).to be(0)
        end
    end

    context 'Validating Model Changes when associating Change to Problem' do

        it 'validate_model_changes_when_change_is_associated_to_problem' do
            Sidekiq::Worker.clear_all
            change = create_change
            test_problem = create_problem
            Sidekiq::Testing.fake! do
              map_itil_records(test_problem, change.id, :change, :link)
            end
            v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
            v2_problem_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'problem_update' }
            v2_change_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'change_update' }
            v2_problem_update_model_changes = v2_problem_update_params[0]['args'][0]['params']['central_changes']['model_changes']
            v2_change_update_model_changes = v2_change_update_params[0]['args'][0]['params']['central_changes']['model_changes']
            association_action = :attached
            v2_problem_update_model_changes = (v2_problem_update_model_changes.to_json)
            v2_change_update_model_changes = (v2_change_update_model_changes.to_json)
            expected_problem_update_model_changes = (problem_itil_association_model_changes(association_action , change).to_json)
            expected_change_update_model_changes = (change_itil_association_model_changes(association_action  , test_problem).to_json)
            v2_problem_parsed = JSON.parse(v2_problem_update_model_changes)
            expected_problem_parsed = JSON.parse(expected_problem_update_model_changes)
            v2_problem_parsed.delete('updated_at')
            expected_problem_parsed.delete('updated_at')
            expect(JsonCompare.get_diff(v2_problem_parsed, expected_problem_parsed)).to eq({})
            expect(JsonCompare.get_diff( JSON.parse(v2_change_update_model_changes) , JSON.parse(expected_change_update_model_changes))).to eq({})
        end

        it 'validate_model_changes_when_change_is_dissociated_from_problem' do
            Sidekiq::Worker.clear_all
            change = create_change
            test_problem = create_problem
            Sidekiq::Testing.fake! do
              map_itil_records(test_problem, change.id, :change, :link)
              map_itil_records(test_problem, change.id, :change, :unlink)
            end
            v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
            v2_problem_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'problem_update' }
            v2_change_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == 'change_update' }
            v2_problem_update_model_changes = v2_problem_update_params[1]['args'][0]['params']['central_changes']['model_changes']
            v2_change_update_model_changes = v2_change_update_params[1]['args'][0]['params']['central_changes']['model_changes']
            association_action = :detached
            v2_problem_update_model_changes = (v2_problem_update_model_changes.to_json)
            v2_change_update_model_changes = (v2_change_update_model_changes.to_json)
            expected_problem_update_model_changes = (problem_itil_association_model_changes(association_action , change).to_json)
            expected_change_update_model_changes = (change_itil_association_model_changes(association_action  , test_problem).to_json)
            v2_problem_parsed = JSON.parse(v2_problem_update_model_changes)
            expected_problem_parsed = JSON.parse(expected_problem_update_model_changes)
            v2_problem_parsed.delete('updated_at')
            expected_problem_parsed.delete('updated_at')
            expect(JsonCompare.get_diff(v2_problem_parsed, expected_problem_parsed)).to eq({})
            expect(JsonCompare.get_diff( JSON.parse(v2_change_update_model_changes) , JSON.parse(expected_change_update_model_changes))).to eq({})
        end

    end

  def problem_itil_association_model_changes(type, item)
    item_details = { type: "change", mapping_type: "change_problem" }
    {
    "#{type}": item_details.merge(display_id: item.display_id , id: item.id , title: item.subject)
    }
  end

  def change_itil_association_model_changes(type , item)
    item_details = {type: "problem"  , mapping_type: 'change_problem'}
    {
      "#{type}": item_details.merge( subject: item.subject , display_id: item.display_id, id: item.id )
    }
  end

    context "Agent Deactivation" do
        before do
            @account.reload
        end
        it "should fail problem creation if assigning it to deactivated agent" do
            #creating deactivated agent
            user = add_test_agent(@account) # it create a agent and returns the user object
            user.deleted = true
            user.save
            itil_problem_params = problem_params
            itil_problem_params[:owner_id] = user.id
            post :create, params: { itil_problem: itil_problem_params }
            expect(response.body).to include("Owner #{I18n.t("js_translations.deactivation.agent_msg")}")
            user.destroy
        end

        it "Responder of problem should be nil if problem is reopen and assigned it to deactivated agent" do
            user = add_test_agent(@account)
            problem = create_problem({owner_id: user.id, status: Itil::ProblemConstants::CLOSED})
            #Now making problem owner as deactive agent
            user.deleted = true
            user.save
            expect(problem.owner_id).to be_eql(user.id)
            problem.reload
            #Now reopening problem
            problem.status = Itil::ProblemConstants::OPEN
            problem.save
            expect(problem.owner_id).to be_eql(nil)
            user.destroy
        end

        it "Responder name of the problem should be name with deactivated sign" do
            user = add_test_agent(@account)
            problem = create_problem({owner_id: user.id, status: Itil::ProblemConstants::CLOSED})
            user.deleted = true
            user.save
            problem.reload
            expect(problem.owner.deactivated_name).to be_eql("#{problem.owner.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
            user.destroy
        end
    end

    context 'ESM Cases' do
      it "should list the workspace logo cache" do
        Account.current.clear_ws_logo_from_cache
        expect(Account.current.ws_logo_from_cache.keys.length).to be_eql(Account.current.workspaces.length)
        Account.current.clear_ws_logo_from_cache
      end
    end

    context 'ESM enabled cases' do
      before(:each) do
        @account = Account.fetch_by_id(@account.id).make_current

        @primary_workspace = @account.workspaces.find_by(primary: true).make_current
        @primary_workspace.problem_fields.create(get_workspace_default_field(:problem)) if !@primary_workspace.problem_fields.find_by(name: 'workspace_id')

      end

      it 'should get new problem page' do
        @account.features.major_incident.destroy #  TODO: MIM:GA check the leakage point and remove this
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        get :new
        assert_response 200
      end

      it 'should get link problem with ticket page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        Account.current.clear_workspaces_from_cache
        Account.current.ticket_fields.unscope(where: :state).where(default: true).each do |field|
          next if field.field_type.eql?('default_workspace')
          mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id)
          Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id) unless mapping
        end
        ticket = create_ticket( { workspace_id: @primary_workspace.display_id })
        get :new_problem, params: { redirect_to: "/helpdesk/tickets/#{ticket.display_id}#associations", id: ticket.display_id }
        assert_response 200
      ensure
        ticket&.destroy
      end

      it 'should get applyworkspace partial page in new_problem page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        custom_text_field = @primary_workspace.problem_fields.create({ name: "customtext_#{Time.zone.now}", label: 'CustomText', field_type: 'custom_text', position: 0, type: 'Itil::ProblemField'})
        get :apply_workspace, params: { itil_problem: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ProblemConstants::OPEN,
                                               priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               problem_body_attributes: { description_html: '<p>Testing</p>' },
                                               planned_effort: 3,
                                               workspace_id: @primary_workspace.display_id
                                            }, format: 'js' }
        assert_response 200
        get :apply_workspace, params: { itil_problem: { email: Faker::Internet.email,
                                               requester_id: "",
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ProblemConstants::OPEN,
                                               priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               planned_effort: 3,
                                               workspace_id: @primary_workspace.display_id,
                                               custom_field_attributes: { "customtext_#{Time.zone.now}" => 'test' }
                                            }, format: 'js', redirect_to: '/helpdesk/tickets/3#associations' }
        assert_response 200
      ensure
        custom_text_field&.destroy
      end

      it 'should get applyworkspace partial page in associations page' do
        allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
        allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        Account.current.ticket_fields.where(default: true).each do |field|
          next if field.field_type.eql?('default_workspace')
          mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id)
          Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_workspace.display_id) unless mapping
        end
        @primary_workspace.make_current
        ticket = create_ticket( { workspace_id: @primary_workspace.display_id })
        get :apply_workspace, params: { itil_problem: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ProblemConstants::OPEN,
                                               priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               problem_body_attributes: { description_html: '<p>Testing</p>' },
                                               workspace_id: @primary_workspace.display_id
                                            },
                                            format: 'js',
                                            redirect_to: "/itil/changes/#{ticket.display_id}#associations",
                                            ticket_display_id: ticket.display_id }
        assert_response 200
        ticket&.destroy
        ticket = create_ticket( { workspace_id: @primary_workspace.display_id })
        get :apply_workspace, params: { itil_problem: { email: Faker::Internet.email,
                                               requester_id: '',
                                               subject: Faker::Lorem.words(number: 2).join(" "),
                                               status: Itil::ProblemConstants::OPEN,
                                               priority: Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                               group_id: '',
                                               problem_body_attributes: { description_html: '<p>Testing</p>' },
                                               workspace_id: @primary_workspace.display_id
                                            },
                                            format: 'js',
                                            ticket_display_id: ticket.display_id }
        assert_response 200
      ensure
        ticket&.destroy
      end

      it 'should get filter based releases' do
        get :index, format: 'js'
        assert_response 200
      end

      it 'should get solution_categories' do
        get :solution_categories, params: { workspace_id: @primary_workspace.display_id, format: :json }
        expect(response).to be_successful
      end

      it 'should build resolution' do
        problem = create_problem({workspace_id: Workspace.primary_workspace_display_id})
        gws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        solution_category = gws.solution_categories.create(name: 'Test Category')
        solution_folder = solution_category.folders.create(name: 'Test Folder', workspace_id: gws.display_id)
        controller.instance_variable_set('@item', problem)
        allow(controller).to receive(:params).and_return({solution_article: { folder_id: solution_folder.id}})
        controller.safe_send(:build_resolution)
        assert_response 200
      ensure
        controller.instance_variable_set('@item', nil)
      end
    end

  describe 'routes' do
    it { is_expected.to route(:get, '/itil/problems').to(action: :index) }
    it { is_expected.to route(:post, '/itil/problems').to(action: :create) }
    it { is_expected.to route(:put, '/itil/problems/1').to(action: :update, id: 1) }
    it { is_expected.to route(:get, '/itil/problems/1').to(action: :show, id: 1) }
    it { is_expected.to route(:get, '/itil/problems/new').to(action: :new) }
    it { is_expected.to route(:patch, '/itil/problems/apply_workspace').to(action: :apply_workspace) }
    it { is_expected.to route(:delete, '/itil/problems/1/delete_forever').to(action: :delete_forever, id: 1) }
  end
end
