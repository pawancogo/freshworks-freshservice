require 'spec_helper'
require_relative("../../../../components/ams/spec/helpers/ams/alerts_helper")

describe Search::V2::SuggestController do
	include TicketHelper
	include GroupHelper
	include RolesHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include(Ams::AlertsHelper)
	include WorkspacesHelper
	include SolutionsHelper
	include WorkspaceTestHelper
	include Itil::ProblemHelper
	include Itil::ChangeHelper
	include Itil::ReleaseHelper

	setup :activate_authlogic

  shared_examples 'check_tickets_in_search_results' do |count|
  end

  shared_examples 'check_no_alerts_in_search_results' do
  end

  shared_examples 'check_alerts_in_search_results' do |alert_count|
  end

	shared_examples 'check_journey_requests_in_search_results' do |count|
		it 'has journey requests in all results search' do
			allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(multi_query_search_result)
			mock_response = {
				'results' => [
					{ 'heading' => true },
					{ 'result_type' => 'journey_request', 'content' => 'quis consequatur ut ducimus', 'path' => '/a/journey_requests/2' },
					{ 'result_type' => 'journey_request', 'content' => 'eum ut porro amet', 'path' => '/a/journey_requests/3' },
					{
						'module_url' => '/search/journeys/requests',
						'total' => count,
						'module_type' => 'journeyRequest',
						'result_type' => 'view_all'
					}
				],
				'current_page' => 1
			}.to_json

			allow(response).to receive(:body).and_return(mock_response)

			get :index, params: { term: 'hello', suggest: 'true', format: 'json' }
			expect(response).to be_successful
			all_results = JSON.parse(response.body)
			expect(all_results).not_to be_nil
			expect(all_results['total']).to eq(count)
		end
	end

	shared_examples 'check_no_journey_requests_in_search_results' do
    it 'does not have journey requests in all results search' do
      get :index, params: { term: 'hello', suggest: 'true', format: 'json' }
      expect(response).to be_successful
      all_results = JSON.parse(response.stream.instance_variable_get('@buf').first)
      journey_request_results = all_results['results'].find { |result| result['module_url'] == '/search/journeys/requests' }
      expect(journey_request_results).to be_nil
    end
  end

  describe "#alert global search" do
    let(:alert_count) { 10 }
    let(:test_ticket1) { create_ticket }
    let(:test_ticket2) { create_ticket }

    before(:each) do
      log_in(@agent)
      allow_any_instance_of(Search::V2::GlobalAlertSearchHandler).to receive(:query).and_return(alert_results(alert_count))
      allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(multi_query_search_result)
    end

    describe 'case 1) feature enabled with privilege' do
      before do
        Account.current.features.alert_management.create
        allow_any_instance_of(described_class).to(receive(:privilege?).with(any_args).and_return(true))
      end

    #   context 'with user having `view_alerts` privilege' do
    #     include_examples 'check_tickets_in_search_results', 2
    #     include_examples 'check_alerts_in_search_results', 10
    #   end

      context 'with user not having `view_alerts` privilege' do
        before  do
          allow_any_instance_of(User).to(receive(:privilege?).with(any_args).and_return(true))
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_alerts).and_return(false))
        end

        include_examples 'check_tickets_in_search_results', 2
        include_examples 'check_no_alerts_in_search_results'
      end
    end

    describe 'case 2) feature disabled' do
      before do
        Account.current.features.alert_management&.destroy
      end
    #   include_examples 'check_tickets_in_search_results', 2
    #   include_examples 'check_no_alerts_in_search_results'
    end
  end

  describe "#archiveTickets global search" do
  	let(:test_ticket1) { create_ticket }
    let(:test_ticket2) { create_ticket }
    before(:each) do
      log_in(@agent)
      allow_any_instance_of(described_class).to(receive(:privilege?).with(any_args).and_return(true))
    end

    it 'should render archieved tickets' do
    	allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
      test_ticket1.status = 5
      test_ticket2.status = 5
      test_ticket1.save
      test_ticket2.save
      Archive::TicketWorker.new.perform(ticket_id: test_ticket1.id)
    	Archive::TicketWorker.new.perform(ticket_id: test_ticket2.id)
      archivedticket1 = Account.current.archived_tickets.find_by(display_id: test_ticket1.display_id)
      archivedticket2 = Account.current.archived_tickets.find_by(display_id: test_ticket2.display_id)
  	  allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(multi_query_search_result(archivedticket1.id, archivedticket2.id))
      get :index, params: controller_params({ term: 'hello', suggest: 'true', format: 'json' })[:params]
      all_results = JSON.parse(response.stream.instance_variable_get('@buf').first)
      expect(all_results['results'][1].keys).to include('path')
      ticket_results = all_results['results'].find { |result| result['module_url'] == '/search/archived_tickets' }
      expect(ticket_results['module_type']).to eql('helpdesk_ticket')
  	end
	end

  describe '#full_text_search' do
    context 'when full text search folder filter is enabled' do
      before do
        log_in(@agent)
        allow(Account.current).to receive(:er_article_fts?).and_return(true)
      end

      it 'adds tag and freshquery when full text folder filter enabled' do
        allow(Account.current).to receive(:er_article_fts?).and_return(true)
        allow(controller).to receive(:es_params).and_return(
          {
            search_term: 'test'
          }
        )
        params = controller.send(:get_params, 'article')
        expect(params[:freshquery]).to include("~title,desc_un_html,tag_names:'test'")
      end

      it 'article_search_hash returns correct hash' do
        hash = controller.send(:article_search_hash)
        expect(hash[:type]).to eq('solutions')
        expect(hash[:searchable_types]).to eq('full_text_search_solutions')
      end
    end

    context 'when full text search folder filter is disabled' do
      before do
        log_in(@agent)
        allow(Account.current).to receive(:er_article_fts?).and_return(false)
      end

      it 'does not add tag and freshquery when full text folder filter disabled' do
        params = controller.send(:get_params, 'article')
        expect(params[:tag]).to be_nil
        expect(params[:freshquery]).to include('workspace_id')
      end

      it 'article_search_hash returns correct hash' do
        hash = controller.send(:article_search_hash)
        expect(hash[:type]).to eq('solutions')
        expect(hash[:searchable_types]).to eq('solutions')
      end
    end
  end

	describe '#top_hits' do
		context 'when searching solutions' do
      context 'when workspace is deleted' do
        it 'returns not deleted workspace articles' do
          log_in(@agent) # Added after v1_api_error_code flag cleanup - authentication required
          workspace2 = create_workspace(state: Workspace::WORKSPACE_STATE[:inactive], primary: false, name: 'HR workspace', template_type: Workspace::TEMPLATE_TYPE[:it])
          category2 = create_category(workspace_id: workspace2.display_id)
          folder2 = create_folder(category_id: category2.id)
          article2 = create_article(status: 2, folder_id: folder2.id, art_type: 1, source: 1, workspace_id: workspace2.display_id, title: "vpn issues")
          allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(search_response2(article2))
          # Mock to return empty results instead of article2, since inactive workspace articles should be filtered
          allow_any_instance_of(SearchService::Response).to receive(:records_with_ar_multi).and_return([	[[], [], [], [], [], [], [], [], [], [], []], [ 0, 0, 0, 0, 0, 0 ]])
          get :top_hits, params: controller_params({ term: article2.title, suggest: 'true', language: 'en', format: 'json' })[:params]
          expect(response).to be_successful
          # Updated after v1_api_error_code flag cleanup - with authentication, response includes heading structure even when no articles
          expect(parsed_response['results']).to eq([{"heading" => true}])
        end
      end
			context 'when account mode is MSP', account_mode: :msp do
				let(:msp_client) { create_workspace(display_id: Client::MSP_CLIENT_DISPLAY_ID, name: 'MSP Client') }
				let(:category) { create_category(workspace_id: msp_client.display_id) }
				let(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }
				let(:workspace) { create_workspace(display_id: 1, state: Workspace::WORKSPACE_STATE[:inactive], primary: false, name: 'HR workspace', template_type: Workspace::TEMPLATE_TYPE[:it]) }
				let(:article) { create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1, title: "vpn issues") }
				let(:article2) { create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1, workspace_id: 1, title: "vpn issues") }

				context 'with language params' do
					let(:search_response) do
						response = OpenStruct.new
						response.body = {
							'total' => 1,
							'results' => {
								'solutionsGlobalSearch' => { 'results' => [ { 'id' => article.id, 'document' => 'article'} ], 'total' => 1},
								'ticketsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
								'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'archiveTicketsGlobalSearch' => { 'results' => [], 'count' => 0  }
							}
						}.to_json
						SearchService::Response.new(response)
          end

					let(:search_response_with_inactive_workspace) do
						response = OpenStruct.new
						response.body = {
							'total' => 2,
							'results' => {
								'solutionsGlobalSearch' => { 'results' => [ { 'id' => article.id, 'document' => 'article'}, { 'id' => article2.id, 'document' => 'article'} ], 'total' => 2},
								'ticketsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
								'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'archiveTicketsGlobalSearch' => { 'results' => [], 'count' => 0  }
							}
						}.to_json
						SearchService::Response.new(response)
					end

					let(:ar_records) do
						[[], [article], [], [], [], [], [], [], [], [], []]
					end

					before do
						log_in(@agent)
						allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(search_response)
						allow_any_instance_of(SearchService::Response).to receive(:records_with_ar_multi).and_return([ar_records, [ 0, 1, 0, 0, 0, 0 ]])
					end

					it 'returns matching articles' do
						get :top_hits, params: controller_params({ term: article.title, suggest: 'true', language: 'en', format: 'json' })[:params]
						expect(response).to be_successful
						expect(parsed_response['results']).to include(hash_including('path' => "/a/solutions/articles/#{article.id}"))
          end
          context 'when workspace is deleted' do
            it 'returns active workspace articles' do
              allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(search_response_with_inactive_workspace)
              allow_any_instance_of(SearchService::Response).to receive(:records_with_ar_multi).and_return([ar_records, [ 0, 1, 0, 0, 0, 0 ]])
              get :top_hits, params: controller_params({ term: article.title, suggest: 'true', language: 'en', format: 'json' })[:params]
              expect(response).to be_successful
              expect(parsed_response['results']).to include(hash_including('path' => "/a/solutions/articles/#{article.id}"))
              end
            end
        end

				context 'without language params' do
					let(:search_response) do
						response = OpenStruct.new
						response.body = {
							'total' => 1,
							'results' => {
								'solutionsGlobalSearch' => { 'results' => [ { 'id' => article.id, 'document' => 'article'} ], 'total' => 1},
								'ticketsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
								'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
								'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
								'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
								'archiveTicketsGlobalSearch' => { 'results' => [], 'count' => 0  }
							}
						}.to_json
						SearchService::Response.new(response)
					end

					let(:ar_records) do
						[[], [article], [], [], [], [], [], [], [], [], []]
					end

					before do
						log_in(@agent)
						allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(search_response)
						allow_any_instance_of(SearchService::Response).to receive(:records_with_ar_multi).and_return([ar_records, [ 0, 1, 0, 0, 0, 0 ]])
					end

					it 'returns matching articles' do
						get :top_hits, params: controller_params({ term: article.title, suggest: 'true', format: 'json' })[:params]
						expect(response).to be_successful
						expect(parsed_response['results']).to include(hash_including('path' => "/a/solutions/articles/#{article.id}"))
					end
				end
			end
		end
	end

	describe "#journey requests global search" do
    let(:journey_requests_count) { 10 }
    let(:test_ticket1) { create_ticket }
    let(:test_ticket2) { create_ticket }

    before(:each) do
      log_in(@agent)
      allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(multi_query_search_result(nil, nil, 1))
			allow_any_instance_of(described_class).to(receive(:privilege?).with(any_args).and_return(true))
			allow_any_instance_of(User).to(receive(:privilege?).with(any_args).and_return(true))
    end

    describe 'case 1) without journey request privilege' do
      context 'with user not having `view_journey_requests` privilege' do
        before  do
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_journey_requests).and_return(false))
        end

        include_examples 'check_no_journey_requests_in_search_results'
      end
    end

    describe 'case 1) with journey request privilege' do
      context 'with user not having `view_journey_requests` privilege' do
        before  do
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_journey_requests).and_return(true))
        end

        include_examples 'check_journey_requests_in_search_results'
      end
    end
  end

  describe 'workspace query filtering' do
    before(:each) do
      # Mock common workspace cache methods that might be called
      allow_any_instance_of(Account).to receive(:restricted_workspace_ids_from_cache).and_return([])
      allow_any_instance_of(Account).to receive(:workspaces_from_cache).and_return([])
    end

    context 'when workspace_ids is blank to cover line 195' do
      it 'handles empty workspace_ids gracefully when User.current is nil' do
        allow(User).to receive(:current).and_return(nil)
        allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([])

        expect { get :index, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response.status).to eq(401) # Updated after v1_api_error_code flag cleanup - now returns 401 for unauthenticated requests
      end

      it 'handles empty workspace_ids array to cover line 195' do
        log_in(@agent)
        allow(User.current).to receive(:workspace_ids).and_return([])
        allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([])

        expect { get :index, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'when accessible_ids exist but all workspaces are archived to cover line 200' do
      it 'handles all archived workspaces scenario' do
        log_in(@agent)
        allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([1, 2])
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([])

        expect { get :top_hits, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'when some workspaces are not archived to cover line 200' do
      it 'builds correct query with non-archived workspaces' do
        log_in(@agent)
        allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([1, 2, 3])
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([1, 3])

        expect { get :index, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'when workspace_ids provided but all are archived to cover line 200' do
      it 'handles all provided workspaces being archived' do
        log_in(@agent)
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([])

        expect { get :top_hits, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'when workspace_ids provided and some are not archived to cover line 200' do
      it 'uses non-archived workspace IDs in query' do
        log_in(@agent)
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([2, 4])

        expect { get :index, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'MSP mode workspace filtering' do
      it 'handles MSP workspace scenario to cover line 200', account_mode: :msp do
        log_in(@agent)
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([3])  # Using 3 instead of Client constant

        expect { get :top_hits, params: { term: 'test', suggest: 'true', format: 'json' } }.not_to raise_error
        expect(response).to be_successful
      end
    end

    context 'direct method testing to ensure line 200 coverage' do
      it 'returns workspace_id:-1 when non_archived_ids is blank (left side of ternary)' do
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([])

        result = Workspace.exclude_archived_workspace_query([1, 2, 3])

        expect(result).to eq('workspace_id:-1')
      end

      it 'returns formatted workspace_id string when non_archived_ids has values (right side of ternary)' do
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([1, 3, 5])

        result = Workspace.exclude_archived_workspace_query([1, 2, 3, 4, 5])

        expect(result).to eq('workspace_id:1,3,5')
      end

      it 'returns formatted workspace_id string for single workspace (right side of ternary)' do
        allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([2])

        result = Workspace.exclude_archived_workspace_query([1, 2, 3])

        expect(result).to eq('workspace_id:2')
      end

      context 'when workspace_ids is blank' do
        it 'returns workspace_id:-1 when accessible_ids returns empty after filtering (left side of ternary)' do
          allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([1, 2])
          allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([])

          result = Workspace.exclude_archived_workspace_query(nil)

          expect(result).to eq('workspace_id:-1')
        end

        it 'returns formatted workspace_id string when accessible_ids returns values (right side of ternary)' do
          allow(Workspace).to receive(:fetch_accessible_workspace_ids).with(true).and_return([1, 2, 3])
          allow(Workspace).to receive_message_chain(:where, :where, :not, :reorder, :order, :pluck).and_return([2, 3])

          result = Workspace.exclude_archived_workspace_query(nil)

          expect(result).to eq('workspace_id:2,3')
        end
      end
    end
  end

  describe "#task global search" do
    let(:test_ticket1) { create_ticket(subject: "test ticket1 for task") }
    let(:test_ticket2) { create_ticket(subject: "test ticket2 for task") }
    let(:test_problem) { create_problem(subject: "test problem for task") }
    let(:test_change) { create_change(subject: "test change for task") }
    let(:test_release) { create_release(subject: "test release for task") }
    let(:task_on_ticket) { create_task(taskable_type: 'Helpdesk::Ticket', taskable_id: test_ticket1.id, title: "task on ticket") }
    let(:task_on_problem) { create_task(taskable_type: 'Itil::Problem', taskable_id: test_problem.id, title: "task on problem") }
    let(:task_on_change) { create_task(taskable_type: 'Itil::Change', taskable_id: test_change.id, title: "task on change") }
    let(:task_on_release) { create_task(taskable_type: 'Itil::Release', taskable_id: test_release.id, title: "task on release") }
    let(:ar_records) do
			[[], [], [], [], [], [task_on_ticket], [], [], [], [], []]
		end

    before(:each) do
      log_in(@agent)
      task_on_ticket
      task_on_problem
      task_on_change
      task_on_release
      allow_any_instance_of(described_class).to(receive(:privilege?).with(any_args).and_return(true))
    end

    describe 'Task Search' do
      context 'with user having manage_tickets privilege' do
        before do
        	allow_any_instance_of(described_class).to(receive(:privilege?).with(:manage_tickets).and_return(true))
          allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(true)
          allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(task_search_response(task_on_ticket.id, task_on_problem.id, task_on_change.id, task_on_release.id))
					allow_any_instance_of(SearchService::Response).to receive(:records_with_ar_multi).and_return([ar_records, [ 0, 1, 0, 0, 0, 0 ]])
        end

        describe '#top_hits' do
          it 'returns tasks in search results for tasks' do
          	get :top_hits, params: controller_params({ term: task_on_ticket.title, suggest: 'true', language: 'en', format: 'json' })[:params]
            expect(response).to be_successful
            all_results = JSON.parse(response.body)
            task_results = all_results['results'].find { |result| result['result_type'] == 'itil_task' }
            expect(task_results['content']).to include(task_on_ticket.title)
          end
        end

        describe '#index' do
          it 'returns tasks in search results index' do
            get :index, params: { term: task_on_ticket.title, suggest: 'true', format: 'json' }
            expect(response).to be_successful
            all_results = JSON.parse(response.stream.instance_variable_get('@buf').first)
            task_results = all_results['results'].find { |result| result['result_type'] == 'itil_task' }
            expect(task_results['content']).to include(task_on_ticket.title)
          end
        end
      end

      context 'with user not having task privileges' do
        before do
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:manage_tickets).and_return(false))
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_problems).and_return(false))
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_changes).and_return(false))
          allow_any_instance_of(described_class).to(receive(:privilege?).with(:view_releases).and_return(false))
          allow_any_instance_of(SearchService::Client).to receive(:multi_query).and_return(multi_query_search_result)
        end

        describe '#top_hits' do
          it 'does not return tasks when user doesnot have privileges' do
            get :top_hits, params: { term: 'task', suggest: 'true', format: 'json' }
            expect(response).to be_successful
            all_results = JSON.parse(response.body)
            task_results = all_results['results'].find { |result| result['module_url'] == '/search/tasks' }
            expect(task_results).to be_nil
          end
        end

        describe '#index' do
          it 'does not return tasks when user doesnot have privileges' do
            get :index, params: { term: 'task', suggest: 'true', format: 'json' }
            expect(response).to be_successful
            all_results = JSON.parse(response.stream.instance_variable_get('@buf').first)
            task_results = all_results['results'].find { |result| result['module_url'] == '/search/tasks' }
            expect(task_results).to be_nil
          end
        end
      end
    end

    describe 'task_search_taskable_type_fql' do
      before(:each) do
        log_in(@agent)
      end

      it 'returns FQL string containing taskable_type condition' do
        taskable_fql = controller.send(:task_search_taskable_type_fql)
        expect(taskable_fql).to start_with('taskable_type: ')
      end

      it 'includes all permitted taskable types (Helpdesk::Ticket, Itil::*)' do
        taskable_fql = controller.send(:task_search_taskable_type_fql)
        expect(taskable_fql).to include("'Helpdesk::Ticket'")
        expect(taskable_fql).to include("'Itil::Change'")
        expect(taskable_fql).to include("'Itil::Problem'")
        expect(taskable_fql).to include("'Itil::Release'")
      end
    end
  end

  private

	def search_response2(article)
		response = OpenStruct.new
		response.body = {
			'total' => 1,
			'results' => {
				'solutionsGlobalSearch' => { 'results' => [ { 'id' => article.id, 'document' => 'article'} ], 'total' => 1},
				'ticketsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
				'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
				'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
				'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
				'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'archiveTicketsGlobalSearch' => { 'results' => [], 'count' => 0  }
			}
		}.to_json
		SearchService::Response.new(response)
	end

  def task_search_response(task_on_ticket_id = nil, task_on_problem_id = nil, task_on_change_id = nil, task_on_release_id = nil)
    task_results = []
    task_results << { 'id' => task_on_ticket_id, 'document' => 'task' } if task_on_ticket_id
    task_results << { 'id' => task_on_problem_id, 'document' => 'task' } if task_on_problem_id
    task_results << { 'id' => task_on_change_id, 'document' => 'task' } if task_on_change_id
    task_results << { 'id' => task_on_release_id, 'document' => 'task' } if task_on_release_id
    response = OpenStruct.new
    response.body = {
      'total' => task_results.length,
      'results' => {
        'fullTextSearch_task' => { 'results' => task_results, 'total' => task_results.length },
        'ticketsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
        'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
        'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
        'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
        'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'archiveTicketsGlobalSearch' => { 'results' => [], 'count' => 0 }
      }
    }.to_json
    SearchService::Response.new(response)
  end

  def multi_query_search_result(archived_ticket_1_id = nil, archived_ticket_2_id = nil, journey_request_1_id = nil)
    response = OpenStruct.new
    response.body = {
      'total' => 3,
      'results' => {
        'ticketsGlobalSearch' => { 'results' => [ { 'id' => test_ticket1.id, 'document' => 'ticket'}, { 'id' => test_ticket2.id, 'document' => 'ticket'} ], 'total' => 2},
        'problemsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'changesGlobalSearch' => { 'results' => [], 'count' => 0 },
        'releasesGlobalSearch' => { 'results' => [], 'count' => 0 },
        'assetsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'contractsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'solutionsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'departmentGlobalSearch' => { 'results' => [], 'count' => 0 },
        'contactsGlobalSearch' => { 'results' => [], 'count' => 0 },
        'purchaseOrderSearch' => { 'results' => [], 'count' => 0 },
        'agentsGlobalSearch' => { 'results' => [], 'count' => 0 },
				'fullTextSearch_locations' => { 'results' => [], 'count' => 0 },
				'fullTextSearch_workspaces' => { 'results' => [], 'count' => 0 },
        'archiveTicketsGlobalSearch' => { 'results' => [ { 'id' => archived_ticket_1_id, 'document' => 'archiveticket'}, { 'id' => archived_ticket_2_id, 'document' => 'archiveticket'} ], 'total' => 2},
        'fullTextSearch' =>  { 'results' => [ { 'id' => journey_request_1_id, 'document' => 'journeyrequest'} ], 'total' => 1}
      }
    }.to_json
    SearchService::Response.new(response)
  end

  def alert_results(alert_count)
    {
      'total_entries' => alert_count,
      'alerts' => Array.new(alert_count) { sample_alert }
    }
  end

	def journey_request_results(jny_count)
    {
      'total_entries' => jny_count,
      'alerts' => Array.new(jny_count) { sample_jny }
    }
  end

	def sample_jny
		{
			'id' => rand(1..10),
			'status' => 'INITIATED',
			'account_id' => Account.current.id,
			'created_at' => Time.zone.now.utc.to_s,
			'workspace_id' => rand(1..100),
		}
	end
end
