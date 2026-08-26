require_relative '../../spec_helper'

describe Itil::LinkModulesController do
  include Solution::Constants
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::Permissions
  include GroupHelper
  include SolutionsHelper
  include Itil::ItilModuleHelper
  include Itil::RequesterGroupHelper

    setup :activate_authlogic
    before(:each) { log_in(@agent) }
    before_all do
      @test_category = create_category( {name: "Portal Article Search #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}"} )
      @everyone = create_folder( {name: 'visible to all', description: 'visible to all new folder', visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:everyone], category_id: @test_category.id } )
    	@permanent = Solution::Category::TYPE_KEYS_BY_TOKEN[:permanent]
    	@workaround = Solution::Category::TYPE_KEYS_BY_TOKEN[:workaround]
    end

	types = {
		:incident => [:change, :problem], 
		:problem => [:incident, :change] , 
		:change => [:incident, :release], 
		:release => [:change]
	}
	
	describe "#search itil actions" do 
		
		types.each do |type, filters|

			filters.each do |filter|

				filter_string = "#{filter.to_s.pluralize}_for_#{type}"

				describe "#search_#{type}" do

					let(:to_be_searched) {  filter.eql?(:incident) ? create_ticket : send("create_#{filter}") }

					context "when search term is present" do 

						# Involves Elastic Search

					end

					context "when search term is not available" do
						# Involves Elastic Search

					end

					after :each do
						response.should render_template "itil/shared/_list_modules"
						response.body.should =~ /#{to_be_searched.subject}/
					end

				end

			end

		end

	end

	describe "#search_solution" do

    context "ES params for solution search" do
      it 'should return es_params for agents with view all solutions privilege' do
      	category_id = create_category.id
      	es_params = {category_id: category_id}
        allow_any_instance_of(User).to receive(:can_view_all_solutions?).and_return(true)
        allow_any_instance_of(Account).to receive(:kbase_multilingual_enabled?).and_return(false)
        allow_any_instance_of(RSpec::ExampleGroups::ItilLinkModulesController::SearchSolution::ESParamsForSolutionSearch).to receive(:params).and_return({workspace_id: 2})
        es_params.merge!(merge_solution_article_es_params(true))
      	expect(es_params[:category_id]).to eq(category_id)
      	expect(es_params[:freshquery]).to eq("workspace_id:1,2 AND language:null")
      	expect(es_params[:restricted_user]).to be_nil
      	expect(es_params[:article_folder_group_ids]).to be_nil
      end
    end

    context "when article_type is permenant solution" do
     before_all do
        @art_type = @permanent
        @article = test_article(folder: @everyone, title: 'visible to all', type: @art_type)
      end
        it "should search article" do
        	log_in(@agent)
        	result_hash = { 'total' => 1, 'results' => [{"id" => @article.id, "document" => "article", "highlight" => {"title" => @article.title}}] }.to_json
        	req_client = Response.new('')
        	req_client.status = 200
        	req_client.body = result_hash
        	allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
        	get :search_solution, params: {problem_id: create_problem.id, search_string: @article.title,  article_type: @art_type}
        	expect(response).to be_successful
        	expect(response.body).to include(@article.title)
        end
    end

    context "when article_type is workaround solution" do
      before_all do
        @art_type = @workaround
        @article = test_article(folder: @everyone, title: 'visible to all', type: @art_type)
      end

      	it "should search article" do
        	log_in(@agent)
        	result_hash = { 'total' => 1, 'results' => [{"id" => @article.id, "document" => "article", "highlight" => {"title" => @article.title}}] }.to_json
        	req_client = Response.new('')
        	req_client.status = 200
        	req_client.body = result_hash
        	allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
        	get :search_solution, params: {problem_id: create_problem.id, search_string: @article.title,  article_type: @art_type}
        	expect(response).to be_successful
        	expect(response.body).to include(@article.title)
        end
    end
  end

	describe "#link_solution" do 

		let(:article) { create_article(:folder_id => create_folder(:category_id => create_category.id).id, :status => Solution::Article::STATUS_KEYS_BY_TOKEN[:published], :art_type => @art_type) }

		context "when solution is permenant" do

			before_all { @art_type = @permanent }

			it("should link solution") { }

		end

		context "when solution is temporary workaround" do

			before_all { @art_type = @workaround }

			it("should link solution") { }

		end

		after :each do 
			get :link_solution, params: { :article_id => article.id, :problem_id => (problem = create_problem).id }
			response.should redirect_to "/itil/problems/#{problem.display_id}"
			problem.problem_articles.find_by(article_id: article.id).should_not be_nil
		end
	end

	class Response
    	attr_accessor :body, :status, :response_headers
    	def initialize(body, status = 200, response_headers = {})
      		@body = body
      		@status = status
      		@response_headers = response_headers
    	end
 end

	private

	def test_article(folder:, title:, status: :published, type: :permanent)
    create_article(title: title,
                   folder_id: folder.id, description: 'new test article',
                   status: status,
                   art_type: type)
    end
end
