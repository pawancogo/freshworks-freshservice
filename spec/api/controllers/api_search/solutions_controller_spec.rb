# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join("spec/support/solutions_helper")
require Rails.root.join("spec/support/workspaces_helper.rb")
module ApiSearch
  RSpec.describe SolutionsController, type: :controller, v2_controller: true do
    include Ticket::TicketsTestHelper
    include SolutionsHelper
    include JsonPattern
    include ApiSearch::SearchSolutionsHelper
    include WorkspacesHelper
    TICKET_SUBJECT = "solutions_controller_test_subject 1"
    TICKET_DESCRIPTION = "solutions_controller_test_description 1"
    ARTICLE_TITLE_1 = "solutions_controller_test_subject"
    ARTICLE_TITLE_2 = "solutions_controller_test_description"
    WORKSPACE_TICKET_SUBJECT = "WORKSPACE_TICKET_SUBJECT 1"
    WORKSPACE_TICKET_DESCRIPTION = "WORKSPACE_TICKET_DESCRIPTION 1"
    WORKSPACE_ARTICLE_TITLE_1 = "WORKSPACE_TICKET_SUBJECT"
    WORKSPACE_ARTICLE_TITLE_2 = "WORKSPACE_TICKET_DESCRIPTION"

    before do
      setup
      stub_private_api
      allow_any_instance_of(ApiSearch::SolutionsController).to receive(:validate_filter_params).and_return(nil)
      @account.solution_articles.delete_all
      @solution_category = create_category(name: unique_solution_category_name('api_search_sol'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
      @solution_folder = create_folder(name: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: @solution_category.id)
      @ticket1 = create_ticket(description: Faker::Lorem.sentence(word_count: 2), subject: (TICKET_SUBJECT))
      @article1 = create_article(title: (ARTICLE_TITLE_1), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), folder_id: @solution_folder.id, user_id: @agent.id)
      @ticket2 = create_ticket(description: (TICKET_DESCRIPTION), subject: Faker::Lorem.sentence(word_count: 2))
      @article2 = create_article(title: (ARTICLE_TITLE_2), description: Faker::Lorem.sentence(word_count: 2), folder_id: @solution_folder.id, user_id: @agent.id)
      @ticket3 = create_ticket(description: "", subject: Faker::Lorem.sentence(word_count: 2))
    end

    def setup_workspace

      @workspace = @account.workspaces.primary_workspace
      workspace_category
      workspace_folder
      allow(Workspace).to receive(:current_workspace).and_return(@workspace)
    end
    def clear_workspace

      @workspace_solution_folder&.destroy
      @workspace_solution_category&.destroy

    end
    def workspace_category(workspace = @workspace)
      @workspace_solution_category = create_category(name: unique_solution_category_name('api_search_ws_sol'), description: Faker::Lorem.sentence(word_count: 3), is_default: false, workspace_id: workspace.display_id)
    end
    def workspace_folder(workspace = @workspace, category = @workspace_solution_category)
      @workspace_solution_folder = create_folder(name: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: category.id, workspace_id: workspace.display_id)
    end
    it "index with ticket subject" do
      stub_search_service_request([@article1.id])
      get(:index, controller_params(id: @ticket1.display_id))
      assert_response(200)
      index_response = JSON.parse(response.body)
      expect(index_response).to match_json_expression(solutions_response_pattern([@article1], @ticket1))
    end
    it "index with ticket description" do
      stub_search_service_request([@article2.id])
      get(:index, controller_params(id: @ticket2.display_id))
      assert_response(200)
      index_response = JSON.parse(response.body)
      expect(index_response).to match_json_expression(solutions_response_pattern([@article2], @ticket2))
    end
    it "index for all visible article" do
      stub_search_service_request([])
      get(:index, controller_params(id: @ticket3.display_id))
      assert_response(200)
      index_response = JSON.parse(response.body)
      expect(index_response).to match_json_expression(solutions_response_pattern([@article1, @article2], @ticket3))
    end
    it "index with search key" do
      stub_search_service_request([@article1.id])
      get(:index, controller_params(id: @ticket3.display_id, search_key: (ARTICLE_TITLE_1)))
      assert_response(200)
      index_response = JSON.parse(response.body)
      expect(index_response).to match_json_expression(solutions_response_pattern([@article1], @ticket3))
    end
    it "index with invalid display id" do
      get(:index, controller_params(id: Faker::Lorem.word))
      assert_response(400)
      match_json([bad_request_error_pattern("id", "Ticket does not exist for provided id")])
    end
    it "index with language" do
      begin
        @account.add_feature(:kbase_multilingual)
        stub_search_service_request([@article2.id])
        get(:index, controller_params(id: @ticket2.display_id, language: "en"))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([@article2], @ticket2))
      ensure
        @account.remove_feature(:kbase_multilingual)
      end
    end
    def create_ticket_with_workspace(options = {}, workspace = @workspace)
      create_ticket(description: ((options[:description] or Faker::Lorem.sentence(word_count: 2))), subject: ((options[:subject] or Faker::Lorem.sentence(word_count: 2))), workspace_id: workspace.display_id)
    end
    def create_article_with_workspace(options = {}, workspace = @workspace, folder = @workspace_solution_folder)
      create_article(title: options[:title], description: ("#{Faker::Lorem.sentence(word_count: 2)}"), language: options[:language], folder_id: folder.id, user_id: @agent.id, workspace_id: workspace.display_id)
    end
    it "index with ticket subject with workspace" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(subject: (WORKSPACE_TICKET_SUBJECT))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with ticket subject with workspace id filter" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(subject: (WORKSPACE_TICKET_SUBJECT))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id, workspace_id: ticket.workspace_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with ticket description with workspace" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(description: (WORKSPACE_TICKET_DESCRIPTION))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_2), language: "fr")
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with ticket description with workspace id filter" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(description: (WORKSPACE_TICKET_DESCRIPTION))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_2), language: "fr")
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id, workspace_id: ticket.workspace_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with ticket description with workspace single mode" do
      begin
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        setup_workspace
        ticket = create_ticket_with_workspace(description: (WORKSPACE_TICKET_DESCRIPTION))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_2), language: "fr")
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure

        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index for all visible article with workspace" do
      begin
        setup_workspace
        @article1&.destroy
        @article2&.destroy
        ticket = create_ticket_with_workspace(description: "")
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([])
        get(:index, controller_params(id: ticket.display_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index for all visible article with workspace id filter" do
      begin
        setup_workspace
        @article1&.destroy
        @article2&.destroy
        ticket = create_ticket_with_workspace(description: "")
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([])
        get(:index, controller_params(id: ticket.display_id, workspace_id: ticket.workspace_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with search key with workspace" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(description: "")
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id, search_key: (WORKSPACE_ARTICLE_TITLE_1)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with search key with workspace id filter" do
      begin
        setup_workspace
        ticket = create_ticket_with_workspace(description: "")
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_1))
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id, search_key: (WORKSPACE_ARTICLE_TITLE_1), workspace_id: ticket.workspace_id))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end
    it "index with invalid display id with workspace" do
      begin
        setup_workspace
        get(:index, controller_params(id: Faker::Lorem.word))
        assert_response(400)
        match_json([bad_request_error_pattern("id", "Ticket does not exist for provided id")])
      ensure
        clear_workspace
      end
    end
    it "index with language with workspace" do
      begin
        setup_workspace
        @account.add_feature(:kbase_multilingual)
        ticket = create_ticket_with_workspace(description: (WORKSPACE_TICKET_DESCRIPTION))
        article = create_article_with_workspace(title: (WORKSPACE_ARTICLE_TITLE_2), language: "fr")
        stub_search_service_request([article.id])
        get(:index, controller_params(id: ticket.display_id, language: "fr"))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(solutions_response_pattern([article], ticket))
      ensure
        @account.remove_feature(:kbase_multilingual)
        ticket&.destroy
        article&.destroy
        clear_workspace
      end
    end

    context '#show' do
      it 'should get article for an ticket' do
        get(:show, params: controller_params({ article_id: @article1.id, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not get article for an ticket if article and ticket workspace id is not same' do
        new_workspace = create_workspace
        allow(Workspace).to receive(:current_workspace).and_return(new_workspace)
        article = create_article(title: (ARTICLE_TITLE_1), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), folder_id: @solution_folder.id, user_id: @agent.id, workspace_id: new_workspace.id)
        get(:show, params: controller_params({ article_id: article.id, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(404)
      end

      it 'should not get article for an ticket if invalid article id is passed' do
        get(:show, params: controller_params({ article_id: Time.now.to_i, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(404)
      end
    end

    context '#show for MSP', account_mode: :msp do
      it 'should get article for an ticket for msp' do
        folder = create_folder(category_id: @solution_category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        article = create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1)
        stub_search_service_request([article.id])
        get(:show, params: controller_params({ article_id: article.id, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        JSON.parse(response.body)['article']['id'].should == article.id
      end

      it 'should get article for an ticket with global applicability for msp' do
        folder = create_folder(category_id: @solution_category.id, applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        article = create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1)
        get(:show, params: controller_params({ article_id: article.id, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        JSON.parse(response.body)['article']['id'].should == article.id
      end

      it 'should not get article for an folder with other than global and parent workspace id for msp' do
        new_workspace = create_workspace
        folder = create_folder(category_id: @solution_category.id, applicable_to_workspace_ids: [ new_workspace.display_id ])
        article = create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1)
        get(:show, params: controller_params({ article_id: article.id, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(404)
      end

      it 'should not get article for an ticket if invalid article id is passed for msp' do
        get(:show, params: controller_params({ article_id: Time.now.to_i, id: @ticket1.display_id})[:params])
        expect(response).to have_http_status(404)
      end
    end

    describe 'performance optimizations' do
      describe '#visible_folder_ids_for_requester' do
        it 'returns empty array when parent has no requester' do
          allow(@ticket1).to receive(:requester).and_return(nil)
          controller.instance_variable_set(:@parent, @ticket1)
          result = controller.send(:visible_folder_ids_for_requester)
          expect(result).to eq([])
        end

        it 'returns folder IDs from FolderVisibilityScope when requester exists' do
          mock_scope = double('FolderVisibilityScope')
          mock_relation = double('ActiveRecord::Relation')
          allow(mock_relation).to receive(:ids).and_return([@solution_folder.id])
          allow(mock_scope).to receive(:call).and_return(mock_relation)
          allow(Solution::FolderVisibilityScope).to receive(:new).with(user: @ticket1.requester).and_return(mock_scope)
          controller.instance_variable_set(:@parent, @ticket1)
          result = controller.send(:visible_folder_ids_for_requester)
          expect(result).to eq([@solution_folder.id])
        end
      end

      describe '#render_options' do
        it 'returns hash with required options' do
          controller.instance_variable_set(:@parent, @ticket1)
          allow(controller).to receive(:visible_folder_ids_for_requester).and_return([@solution_folder.id])
          result = controller.send(:render_options)
          expect(result).to eq({
            view: :private_ticket_search_index,
            portal_host: @ticket1.portal_host,
            visible_folder_ids: [@solution_folder.id]
          })
        end
      end

      describe 'index action integration' do
        it 'calls render_options method during index action' do
          allow_any_instance_of(ApiSearch::SolutionsController).to receive(:validate_filter_params)
          expect_any_instance_of(ApiSearch::SolutionsController).to receive(:render_options).and_call_original

          stub_search_service_request([@article1.id])
          get(:index, params: { id: @ticket1.display_id, format: 'json', version: 'v2' })
          assert_response(200)
        end

        it 'passes render_options to render_view method' do
          allow_any_instance_of(ApiSearch::SolutionsController).to receive(:validate_filter_params)
          expect_any_instance_of(ApiSearch::SolutionsController).to receive(:render_view).with(
            Solution::ArticleBlueprint,
            anything,
            200,
            kind_of(Hash)
          ).and_call_original

          stub_search_service_request([@article1.id])
          get(:index, params: { id: @ticket1.display_id, format: 'json', version: 'v2' })
          assert_response(200)
        end
      end
    end
  end
end
