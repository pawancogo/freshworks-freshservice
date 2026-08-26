require 'spec_helper'

describe Search::V2::SpotlightController do
	include GroupHelper
	include RolesHelper
	include TicketHelper
	include Cmdb::CmdbTestHelper
	include WorkspacesHelper
	include Itil::ItilModuleHelper
	include Itil::ChangeHelper
	include Cmdb::ProductHelper
	include Cmdb::ProductHelper
	include Itil::ProblemHelper
	include Itil::ReleaseHelper

	setup :activate_authlogic

  describe 'solutions search' do
    context 'when full text search folder filter is enabled' do
      before do
        login_admin
        allow_any_instance_of(Account).to receive(:er_article_fts?).and_return(true)
      end

      it 'should return solutions' do
        get :solutions, params: { term: 'test', format: 'json' }
        expect(response).to be_successful
        freshquery = Solution::Article::FullTextSearch.new(
          params: controller.send(:solution_search_params)
        ).freshquery
        expect(freshquery).to include("~title,desc_un_html,tag_names:'test'")
      end
    end

    context 'when full text search folder filter is disabled' do
      before do
        login_admin
        allow_any_instance_of(Account).to receive(:er_article_fts?).and_return(false)
      end

      it 'should return solutions' do
        get :solutions, params: { term: 'test', format: 'json' }
        expect(response).to be_successful
        expect(controller.send(:construct_es_params)[:freshquery]).to include('workspace_id')
      end
    end

    context 'when search sort is relevance' do
      before do
        login_admin
        allow_any_instance_of(Account).to receive(:er_article_fts?).and_return(true)
      end

      it 'does not include sort params in solution search params' do
        controller.instance_variable_set(:@search_sort, 'relevance')
        controller.instance_variable_set(:@sort_direction, 'desc')
        params = controller.send(:solution_search_params)
        expect(params[:sort_by]).to be_nil
        expect(params[:dir]).to be_nil
      end
    end

    context 'when user lacks view_solutions privilege' do
      before do
        login_admin
        allow(controller).to receive(:privilege?).with(:view_solutions).and_return(false)
      end

      it 'redirects to the all search page' do
        get :solutions, params: { term: 'test', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

	describe '#ticket filter search' do
		it 'should filter the tickets with given workspace' do
			login_admin
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      ws1 = create_workspace(name: "ws-#{SecureRandom.hex(4)}", template_type: :hr)
      ws2 = create_workspace(name: "ws-#{SecureRandom.hex(4)}", template_type: :hr)
      Account.current.clear_workspaces_from_cache
			ticket_subject1 = Faker::Lorem.sentence
			ticket_subject2 = ticket_subject1 + Faker::Lorem.sentence
      create_ticket({subject: ticket_subject1, workspace_id: ws1.display_id, ticket_type: "Case"})
      create_ticket({subject: ticket_subject2, workspace_id: ws2.display_id, ticket_type: "Case"})
			options = "[{\"workspace_id\": \"#{ws1.display_id}\"}]"
			get :tickets, params: { term: ticket_subject1, suggest: nil, data_hash: options, format: "json" }
			response.should be_successful
		end
	end

	describe "#alert search" do
		before_all do
		    new_group = create_group(@account)
			@global_asset_role = create_role({ name: Faker::Name.name, privilege_list: ["view_alerts", "0", "view_ci", "manage_configuration_settings", "", "edit_note_own", "0", "0", "view_admin", "edit_note_own", "0", "0", "view_admin"], modules_scope: { "tickets_scope" => "0", "cmdb_scope" => "12" } })
			@global_user = add_agent(@account, { role_ids: [@global_asset_role.id], active: true, group_id: new_group.id })
		end

		before(:each) do
			login_admin
		end

		def sample_alert
	      {
	        "id" => rand(1..10),
	        "description" => Faker::Name.name,
	        "resource" => Faker::Name.name,
	        "alert_group_key" => Faker::Name.name,
	        "severity" => "critical",
	        "state" => "open",
	        "subject" => "hello",
	        "message" => Faker::Name.name,
	        "acknowledged_by" => rand(1..100),
	        "metric_name" => Faker::Name.name,
	        "metric_value" => "#{rand(1..100)}",
	        "node" => Faker::Name.name,
	        "additional_info" => { custom_attribute1: Faker::Lorem.word, custom_attribute2: Faker::Lorem.word, custom_attribute3: Faker::Lorem.word },
	        "updated_by" => Faker::Name.name,
	        "tags" => [Faker::Name.name, Faker::Name.name],
	        "created_at" => Time.zone.now.utc.to_s,
	        "occurrence_time" => Time.zone.now.utc.to_s,
	        "recent_severity_count" => 1,
	        "incident_id" => rand(1..100),
	        "workspace_id" => rand(1..100),
	        "asset_id" => rand(1..100)
	      }
	    end
	end

	describe "#journey request search" do

		before(:each) do
			login_admin
			Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
		end

		it "should do search of all journey requests for search query" do
			get :journey_requests, params: { term: sample_journey_request['title'], suggest: "true", format: "json" }
			expect(response).to be_successful
		end

		it "should do search of all journey requests based on suggest for search query" do
			get :journey_requests, params: { term: sample_journey_request['title'], suggest: "true", format: "json" }
			expect(response).to be_successful
		end

		def sample_journey_request
	      {
	        "id" => rand(1..10),
	        "status" => "initiated",
	        "title" => "hello",
	        "is_deleted" => false,
	        "created_at" => Time.zone.now.utc.to_s,
					"display_id" => "JNY-31"
	      }
	    end
	end

	describe 'it should send the complete term to search if the term starts with *' do
		it "in change" do
      login_admin
      create_change({subject: '*test'})
      get :changes, params: { term: '*test', format: 'json' }
      expect(assigns(:es_search_term)).to eq('*test')
    end

    it "in problem" do
      login_admin
      create_problem({subject: '*test'})
      get :problems, params: { term: '*test', format: 'json' }
      expect(assigns(:es_search_term)).to eq('*test')
    end

    it "in release" do
      login_admin
      create_release({subject: '*test'})
      get :problems, params: { term: '*test', format: 'json' }
      expect(assigns(:es_search_term)).to eq('*test')
    end
	end

	describe "#alert filter" do
		context "when user search for filter" do
			before_all do
			  	@account.features.alert_management.create
			end

			before(:each) do
				login_admin
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			end

			it "returns a successful response" do
				allow(Search::V2::GlobalAlertSearchHandler).to receive(:new).and_return(double(query: {}))
			    get :alert_filters, params: { term: "sample", suggest: "true", format: "json" }
			    expect(response).to be_successful
			end

			it "returns a successful response with data_hash" do
				allow(Search::V2::GlobalAlertSearchHandler).to receive(:new).and_return(double(query: {}))
			    get :alert_filters, params: { term: "sample", suggest: "true", format: "json",  data_hash: "[{\"workspace_id\": \"2\"}, {\"integration_id\": \"1\"}]" }
			    expect(response).to be_successful
			end
		end
	end

	describe "#workspaces" do
		context "when the user has the :view_workspace privilege" do
			it "returns clients within the global search context" do
				login_admin

				allow_any_instance_of(ClientWorkspaceStrategy).to receive(:validate_location).and_return(true)
				allow_any_instance_of(ClientWorkspaceStrategy).to receive(:save_location).and_return(true)
				location_attributes = {'location_id' => 123}
				client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id:100, location_attributes: location_attributes, meta_data:{"primary_contact":{"p_c_email": "amith.bachan@gmail.com", "last_name": "Bachan", "first_name": "Amithab"}, "location_id": 123}, strategy_type: 2)
				client_workspace_strategy.save!

				client = instance_double(Client, name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: 1, workspace_strategy: client_workspace_strategy, description: Faker::Lorem.characters(number: 8), created_at: Time.zone.now.utc.to_s, human_display_id: "CLI-1")

				allow(client).to receive_message_chain(:class, :model_name, :singular).and_return('client')
				allow(client).to receive(:es_highlight).with('name').and_return('Mocked Name')
				allow(client).to receive_message_chain(:preferences, :[]).with(:logo).and_return('Mocked Logo URL')
				allow(client).to receive(:human_display_id).and_return('Mocked Display ID')

				address = double('address', city: 'Test City', country: 'Test Country', zipcode: 123456)

				location = double('Cmdb::Location', id: 123, name: 'Test Location', address: address)
				allow(Cmdb::Location).to receive(:find_by).with(anything).and_return(location)

				search_results = double('search_results', total_entries: 1, records_with_ar: Search::V2::PaginationWrapper.new([client], { page: 1, from: 0, per_page: 10 }.merge(total_entries: 1)))

				allow(controller).to receive(:privilege?).with(:view_workspace).and_return(true)
				allow(SearchService::Client).to receive(:new).with(anything).and_return(double(query: search_results))

				get :workspaces, params: { term: 'test' }, format: :json
				expect(response).to be_successful
			end
		end
	end

	describe "#locations" do
		context "when the user has the :view_locations privilege" do
			it "returns locations within the global search context" do
				login_admin
				location = create_location
				allow(controller).to receive(:privilege?).with(:view_locations).and_return(true)
				search_results = double('search_results', total_entries: 1, records_with_ar: Search::V2::PaginationWrapper.new([location], { page: 1, from: 0, per_page: 10 }.merge(total_entries: 1)))
				allow(SearchService::Client).to receive(:new).with(anything).and_return(double(query: search_results))
				get :locations, params: { term: "test" }, format: :json
				expect(response).to be_successful
			end
		end
	end

	describe "#extract_filter_params" do
		before(:each) do
			login_admin
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
		end

		context "when group_id filter with -1 is passed" do
			it "generates group_id:null in the FQL query" do
				base_fql = "workspace_id:25"
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}].to_json

				filter_query_hash = double('TaskFilterQueryHash')
				allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
				allow(filter_query_hash).to receive(:to_system_format).and_return([{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}])

				filter_builder = double('EsFilterBuilder')
				allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
				allow(filter_builder).to receive(:filter_params).and_return({
					data_hash: [{
						"condition" => "group_id",
						"operator" => "is_in",
						"value" => ["-1"],
						"type" => "default"
					}]
				})
				allow(filter_builder).to receive(:parent_module_name).and_return(nil)
				allow(filter_builder).to receive(:build_execution_params).and_return({})

				es_filter = double('TaskEsFilter')
				allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
				allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:null)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.params[:data_hash] = data_hash

				result = controller.send(:extract_filter_params, base_fql)

				expect(Filter::TaskEsFilter).to have_received(:new).with(
					anything,
					nil,
					anything,
					from_search_filter: true
				)
				expect(result).to include("(group_id:null)")
				expect(result).to start_with(base_fql)
			end
		end

		context "when group_id filter with -1 and other values is passed" do
			it "combines group_id values with null using OR" do
				base_fql = "workspace_id:25"
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1", "1", "2"],
					"type" => "default"
				}].to_json

				filter_query_hash = double('TaskFilterQueryHash')
				allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
				allow(filter_query_hash).to receive(:to_system_format).and_return([{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1", "1", "2"],
					"type" => "default"
				}])

			filter_builder = double('EsFilterBuilder')
			allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
			allow(filter_builder).to receive(:filter_params).and_return({
				data_hash: [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1", "1", "2"],
					"type" => "default"
				}]
			})
			allow(filter_builder).to receive(:parent_module_name).and_return(nil)
			allow(filter_builder).to receive(:build_execution_params).and_return({})

			# Mock Filter::TaskEsFilter
			es_filter = double('TaskEsFilter')
			allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
			allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:1,2 OR group_id:null)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.params[:data_hash] = data_hash

				result = controller.send(:extract_filter_params, base_fql)

				expect(Filter::TaskEsFilter).to have_received(:new).with(
					anything,
					nil,
					anything,
					from_search_filter: true
				)
				expect(result).to include("(group_id:1,2 OR group_id:null)")
				expect(result).to start_with(base_fql)
				expect(result).to include(" AND ")
			end
		end

		context "when multiple filters are passed" do
			it "appends all filter conditions to the base FQL query" do
				base_fql = "workspace_id:25"
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}, {
					"condition" => "status",
					"operator" => "is_in",
					"value" => %w(1 2),
					"type" => "default"
				}].to_json

				filter_query_hash = double('TaskFilterQueryHash')
				allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
				allow(filter_query_hash).to receive(:to_system_format).and_return([{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}, {
					"condition" => "status",
					"operator" => "is_in",
					"value" =>  %w(1 2),
					"type" => "default"
				}])

			filter_builder = double('EsFilterBuilder')
			allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
			allow(filter_builder).to receive(:filter_params).and_return({
				data_hash: [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}, {
					"condition" => "status",
					"operator" => "is_in",
					"value" => %w(1 2),
					"type" => "default"
				}]
			})
			allow(filter_builder).to receive(:parent_module_name).and_return(nil)
			allow(filter_builder).to receive(:build_execution_params).and_return({})

			# Mock Filter::TaskEsFilter
			es_filter = double('TaskEsFilter')
			allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
			allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:null) AND (status:1,2)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.params[:data_hash] = data_hash

				result = controller.send(:extract_filter_params, base_fql)

				expect(result).to include("(group_id:null)")
				expect(result).to include("(status:1,2)")
				expect(result).to start_with(base_fql)
				expect(result).to include(" AND ")
			end
		end

		context "when page refresh happened with task filter options are present" do
			it "uses already retained value when filter hash value is null" do
				base_fql = 'workspace_id:2'
				current_options = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}]

				filter_query_hash = double('TaskFilterQueryHash')
				allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
				allow(filter_query_hash).to receive(:to_system_format).and_return([{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}])

				filter_builder = double('EsFilterBuilder')
				allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
				allow(filter_builder).to receive(:filter_params).and_return({
					data_hash: [{
						"condition" => "group_id",
						"operator" => "is_in",
						"value" => ["-1"],
						"type" => "default"
					}]
				})
				allow(filter_builder).to receive(:parent_module_name).and_return(nil)
				allow(filter_builder).to receive(:build_execution_params).and_return({})

				es_filter = double('TaskEsFilter')
				allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
				allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:null)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.instance_variable_set(:@current_options, current_options)
				controller.params[:data_hash] = nil

				result = controller.send(:extract_filter_params, base_fql)

				expect(Task::TaskFilterQueryHash).to have_received(:new).with(current_options)
				expect(result).to include("(group_id:null)")
				expect(result).to start_with(base_fql)
			end

			it "uses filter hash value when refresh happened" do
				base_fql = "workspace_id:25"
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}].to_json
				current_options = [{
					"condition" => "status",
					"operator" => "is_in",
					"value" => %w(1 2),
					"type" => "default"
				}]

				filter_query_hash = double('TaskFilterQueryHash')
				allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
				allow(filter_query_hash).to receive(:to_system_format).and_return([{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}])

				filter_builder = double('EsFilterBuilder')
				allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
				allow(filter_builder).to receive(:filter_params).and_return({
					data_hash: [{
						"condition" => "group_id",
						"operator" => "is_in",
						"value" => ["-1"],
						"type" => "default"
					}]
				})
				allow(filter_builder).to receive(:parent_module_name).and_return(nil)
				allow(filter_builder).to receive(:build_execution_params).and_return({})

				es_filter = double('TaskEsFilter')
				allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
				allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:null)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.instance_variable_set(:@current_options, current_options)
				controller.params[:data_hash] = data_hash

				result = controller.send(:extract_filter_params, base_fql)

				expect(Task::TaskFilterQueryHash).to have_received(:new).with(JSON.parse(data_hash))
				expect(result).to include("(group_id:null)")
				expect(result).to start_with(base_fql)
			end
		end

		context "integration with handle_task_search" do
			it "calls extract_filter_params when filter_param_exist? returns true" do
				base_fql = "workspace_id:25"
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}].to_json

			allow(controller).to receive(:get_task_es_param).and_return(base_fql)

			filter_query_hash = double('TaskFilterQueryHash')
			allow(Task::TaskFilterQueryHash).to receive(:new).and_return(filter_query_hash)
			allow(filter_query_hash).to receive(:to_system_format).and_return([{
				"condition" => "group_id",
				"operator" => "is_in",
				"value" => ["-1"],
				"type" => "default"
			}])

			filter_builder = double('EsFilterBuilder')
			allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
			allow(filter_builder).to receive(:filter_params).and_return({
				data_hash: [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}]
			})
			allow(filter_builder).to receive(:parent_module_name).and_return(nil)
			allow(filter_builder).to receive(:build_execution_params).and_return({})

			es_filter = double('TaskEsFilter')
			allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter)
			allow(es_filter).to receive(:global_search_fql_query).and_return("(group_id:null)")

				controller.instance_variable_set(:@search_context, :tasks_global_search)
				controller.instance_variable_set(:@current_options, nil)
				controller.params[:data_hash] = data_hash

				es_params = {}
				controller.send(:handle_task_search, es_params)

				expect(Filter::TaskEsFilter).to have_received(:new).with(
					anything,
					nil,
					anything,
					from_search_filter: true
				)
				expect(es_params[:freshquery]).to include("(group_id:null)")
				expect(es_params[:freshquery]).to start_with(base_fql)
			end
		end

		context "task_search_taskable_type_fql" do
			before(:each) do
				login_admin
			end

			it "returns FQL string containing taskable_type and all permitted taskable types" do
				taskable_fql = controller.send(:task_search_taskable_type_fql)
				expect(taskable_fql).to start_with("taskable_type: ")
				expect(taskable_fql).to include("'Helpdesk::Ticket'")
				expect(taskable_fql).to include("'Itil::Change'")
				expect(taskable_fql).to include("'Itil::Problem'")
				expect(taskable_fql).to include("'Itil::Release'")
			end
		end
	end

	describe '#save_search_filters' do
		before(:each) do
			login_admin
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
		end

		context 'when task_search_enabled? is true and action_name is tasks' do
			before do
				allow_any_instance_of(described_class).to receive(:task_search_enabled?).and_return(true)
				allow_any_instance_of(described_class).to receive(:action_name).and_return('tasks')
				allow_any_instance_of(described_class).to receive(:redis_key).and_return(:search_task_filter)
			end

			it 'parses data_hash directly without merging when data_hash is an array' do
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => [Account.current.groups.first.id.to_s],
					"type" => "default"
				}].to_json

				redis_key = Redis::RedisKeys.multi_key(:search_task_filter, Account.current.id, User.current.id)
				expect_any_instance_of(described_class).to receive(:set_others_redis_key).with(
					redis_key,
					data_hash,
					1800
				)

				controller.params[:data_hash] = data_hash
				controller.send(:save_search_filters)

				expect(controller.instance_variable_get(:@current_options)).to eq(JSON.parse(data_hash))
			end

			it 'removes redis key when data_hash is empty array' do
				data_hash = [].to_json

				redis_key = Redis::RedisKeys.multi_key(:search_task_filter, Account.current.id, User.current.id)
				expect_any_instance_of(described_class).to receive(:remove_others_redis_key).with(redis_key)

				controller.params[:data_hash] = data_hash
				controller.send(:save_search_filters)

				expect(controller.instance_variable_get(:@current_options)).to eq([])
			end

			it 'handles complex filter data correctly' do
				data_hash = [{
					"condition" => "group_id",
					"operator" => "is_in",
					"value" => ["-1"],
					"type" => "default"
				}, {
					"condition" => "status",
					"operator" => "is_in",
					"value" => %w(1 2),
					"type" => "default"
				}].to_json

				redis_key = Redis::RedisKeys.multi_key(:search_task_filter, Account.current.id, User.current.id)
				expect_any_instance_of(described_class).to receive(:set_others_redis_key).with(
					redis_key,
					data_hash,
					1800
				)

				controller.params[:data_hash] = data_hash
				controller.send(:save_search_filters)

				parsed_options = controller.instance_variable_get(:@current_options)
				expect(parsed_options).to be_an(Array)
				expect(parsed_options.length).to eq(2)
				expect(parsed_options.first["condition"]).to eq("group_id")
			end

			it 'does not call redis methods when data_hash is nil' do
				controller.params[:data_hash] = nil
				expect_any_instance_of(described_class).not_to receive(:set_others_redis_key)
				expect_any_instance_of(described_class).not_to receive(:remove_others_redis_key)

				controller.send(:save_search_filters)
			end

			it 'removes redis key when data_hash is blank' do
				controller.params[:data_hash] = ''
				redis_key = Redis::RedisKeys.multi_key(:search_task_filter, Account.current.id, User.current.id)

				# When data_hash is blank, the code handles it (possibly via error handling)
				# and results in @current_options being empty, which triggers remove_others_redis_key
				expect_any_instance_of(described_class).to receive(:remove_others_redis_key).with(redis_key)
				expect_any_instance_of(described_class).not_to receive(:set_others_redis_key)
				controller.send(:save_search_filters)
			end
		end

		context 'when task_search_enabled? is false or action_name is not tasks' do
			before do
				allow_any_instance_of(described_class).to receive(:task_search_enabled?).and_return(false)
				allow_any_instance_of(described_class).to receive(:action_name).and_return('tickets')
				allow_any_instance_of(described_class).to receive(:redis_key).and_return(:search_ticket_filter)
			end

			it 'merges data_hash when it is an array' do
				data_hash = [{
					"workspace_id" => "25"
				}, {
					"status" => "1"
				}].to_json

				redis_key = Redis::RedisKeys.multi_key(:search_ticket_filter, Account.current.id, User.current.id)
				merged_hash = { "workspace_id" => "25", "status" => "1" }
				expect_any_instance_of(described_class).to receive(:set_others_redis_key).with(
					redis_key,
					merged_hash.to_json,
					1800
				)

				controller.params[:data_hash] = data_hash
				controller.send(:save_search_filters)

				expect(controller.instance_variable_get(:@current_options)).to eq(merged_hash)
			end
		end
	end

	# Classification: Medium | Type: Branch Coverage | Scenario: resolved_workspace_id agent vs non-agent
	# Impact: validates Search::V2::SearchHelper agent? branch in resolved_belongs_to_workspace_id and resolved_workspace_id
	describe '#resolved_workspace_id and #resolved_belongs_to_workspace_id agent check' do
		before do
			login_admin
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
		end

		context 'when user is an agent' do
			before do
				agent_user = double('agent_user', agent?: true)
				allow(controller).to receive(:current_user).and_return(agent_user)
				allow(controller).to receive(:permissible_workspaces).and_return([1, 2, 3])
			end

			it 'intersects with permissible_workspaces for belongs_to_workspace_id' do
				controller.params = ActionController::Parameters.new(belongs_to_workspace_id: '1,4')
				controller.remove_instance_variable(:@resolved_belongs_to_workspace_id) if controller.instance_variable_defined?(:@resolved_belongs_to_workspace_id)
				result = controller.send(:resolved_belongs_to_workspace_id)
				expect(result).to eq([1])
			end

			it 'intersects with permissible_workspaces for workspace_id' do
				controller.params = ActionController::Parameters.new(workspace_id: '2,4')
				controller.remove_instance_variable(:@resolved_workspace_id) if controller.instance_variable_defined?(:@resolved_workspace_id)
				result = controller.send(:resolved_workspace_id)
				expect(result).to eq([2])
			end
		end

		context 'when user is not an agent' do
			before do
				contact_user = double('contact_user', agent?: false)
				allow(controller).to receive(:current_user).and_return(contact_user)
				allow(controller).to receive(:permissible_workspaces).and_return([1, 2])
			end

			it 'returns raw IDs without intersection for belongs_to_workspace_id' do
				controller.params = ActionController::Parameters.new(belongs_to_workspace_id: '5,6')
				controller.remove_instance_variable(:@resolved_belongs_to_workspace_id) if controller.instance_variable_defined?(:@resolved_belongs_to_workspace_id)
				result = controller.send(:resolved_belongs_to_workspace_id)
				expect(result).to eq([5, 6])
			end

			it 'returns raw IDs without intersection for workspace_id' do
				controller.params = ActionController::Parameters.new(workspace_id: '7,8')
				controller.remove_instance_variable(:@resolved_workspace_id) if controller.instance_variable_defined?(:@resolved_workspace_id)
				result = controller.send(:resolved_workspace_id)
				expect(result).to eq([7, 8])
			end
		end

		context 'when param is absent' do
			before do
				controller.params = ActionController::Parameters.new({})
			end

			it 'returns permissible_workspaces for belongs_to_workspace_id' do
				allow(controller).to receive(:permissible_workspaces).and_return([10, 20])
				controller.remove_instance_variable(:@resolved_belongs_to_workspace_id) if controller.instance_variable_defined?(:@resolved_belongs_to_workspace_id)
				result = controller.send(:resolved_belongs_to_workspace_id)
				expect(result).to eq([10, 20])
			end

			it 'returns permissible_workspaces for workspace_id' do
				allow(controller).to receive(:permissible_workspaces).and_return([30, 40])
				controller.remove_instance_variable(:@resolved_workspace_id) if controller.instance_variable_defined?(:@resolved_workspace_id)
				result = controller.send(:resolved_workspace_id)
				expect(result).to eq([30, 40])
			end
		end
	end

	# Classification: Medium | Type: Branch Coverage | Scenario: initialize_search_parameters trash view sorting
	# Impact: validates solutions trash view sorting branch in initialize_search_parameters
	describe '#initialize_search_parameters trash sorting' do
		before do
			login_admin
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			allow(controller).to receive(:current_account).and_return(@account)
			controller.instance_variable_set(:@current_page, 1)
		end

		context 'when soft delete feature is enabled' do
			before { allow(@account).to receive(:er_solution_soft_delete?).and_return(true) }

			it 'sets search_sort and sort_direction from params for solutions trash view' do
				sort_by = Faker::Lorem.word
				dir = 'asc'
				controller.params = ActionController::Parameters.new(
					action: 'solutions', filter: 'trash', sort_by: sort_by, dir: dir
				)
				controller.send(:initialize_search_parameters)
				expect(controller.instance_variable_get(:@search_sort)).to eq(sort_by)
				expect(controller.instance_variable_get(:@sort_direction)).to eq(dir)
			end

			it 'falls back to updated_at sort when no sort params for solutions trash view' do
				controller.params = ActionController::Parameters.new(
					action: 'solutions', filter: 'trash'
				)
				controller.send(:initialize_search_parameters)
				expect(controller.instance_variable_get(:@search_sort)).to eq('updated_at')
				expect(controller.instance_variable_get(:@sort_direction)).to eq('desc')
			end

			it 'uses default sorting when filter is not trash' do
				controller.params = ActionController::Parameters.new(
					action: 'solutions', search_sort: Faker::Lorem.word
				)
				controller.send(:initialize_search_parameters)
				expect(controller.instance_variable_get(:@sort_direction)).to eq('desc')
			end
		end

		context 'when soft delete feature is disabled' do
			before { allow(@account).to receive(:er_solution_soft_delete?).and_return(false) }

			it 'uses default sorting for solutions trash' do
				controller.params = ActionController::Parameters.new(
					action: 'solutions', filter: 'trash', sort_by: 'title'
				)
				controller.send(:initialize_search_parameters)
				expect(controller.instance_variable_get(:@search_sort)).to be_nil
				expect(controller.instance_variable_get(:@sort_direction)).to eq('desc')
			end
		end
	end
end
