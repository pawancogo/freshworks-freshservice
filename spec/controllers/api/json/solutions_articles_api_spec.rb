require 'spec_helper'

RSpec.describe Solution::ArticlesController do
  include APIAuthHelper
  include SolutionsHelper

  before_all do
    @user = create_dummy_customer
    @solution_category = create_category({ name: unique_solution_category_name('sol_articles_api'),
      description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    @solution_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :visibility => 1,:category_id => @solution_category.id } )
  end

  before(:each) do
    request.host = @account.full_domain
    http_login(@agent)
  end

  it "should be able to create a solution article" do
    params = article_api_params
    post :create, params: params.merge!(:category_id=>@solution_category.id,:folder_id=>@solution_folder.id, :tags => {:name => "new"}), format: :json, headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = (response.status === 201) && compare_api_keys(result["article"].keys - ["version_id"], APIHelper::SOLUTION_ARTICLE_ATTRIBS)
    expected.should be(true)
  end

  it "should be able to update a solution article" do
    params = article_api_params
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @solution_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
    put :update, params: params.merge!(:category_id=>@solution_category.id,:folder_id=>@solution_folder.id, :id=>@test_article.id, :tags => {:name => "new"}), format: :json, headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = (response.status === 200) && compare_api_keys(result["article"].keys - ["version_id"], APIHelper::SOLUTION_ARTICLE_ATTRIBS)
    expected.should be(true)
  end
  it "should be able to view a solution article" do
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @solution_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
    get :show, format: :json, params: { :category_id=>@solution_category.id,:folder_id=>@solution_folder.id,:id => @test_article.id }
    result = parse_json(response)
    expected = (response.status === 200) && compare_api_keys(result["article"].keys - ["version_id"], APIHelper::SOLUTION_ARTICLE_ATTRIBS)
    expected.should be(true)
  end
  it "should be able to delete a solution article" do
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @solution_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
    delete :destroy, format: :json, params: { :id => @test_article.id }
    expected = (response.status === 200)
    expected.should be(true)
  end

  it "should not be able to delete a solution article not owned by the agent and not delete_solution privilege" do
    test_agent = add_test_agent(@account, {role: Role.find_by(name: "Problem Manager").id})
    http_login(test_agent)
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @solution_folder.id, :status => "2", :art_type => "1" } )
    delete :destroy, format: :json, params: { :id => @test_article.id }
    expect(JSON.parse(response.body)).to eq({"access_denied" => true})
  end

  it "should  be able to delete a solution article owned by the agent and not have delete_solution privilege" do
    test_agent = add_test_agent(@account, {role: Role.find_by(name: "Problem Manager").id})
    http_login(test_agent)
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @solution_folder.id, :user_id => test_agent.id, :status => "2", :art_type => "1" } )
    delete :destroy, format: :json, params: { :id => @test_article.id }
    expect(response).to be_successful
    @account.solution_articles.exists?(@test_article.id).should be false
  end

  #negative checks

  #For Freshservice
  it "should not be able to create a solution article without title" do
    params = {"solution_article"=> { "description"=>Faker::Lorem.sentence(word_count: 3), "folder_id"=>1}}
    post :create, format: :json, params: params.merge!(:category_id=>@solution_category.id,:folder_id=>@solution_folder.id, :tags => {:name => "new"}), headers: { content_type: 'application/json' }
    response.status.should === 422
  end
  
  def article_api_params
    {
      "solution_article"=>
        {
          "title"=>Faker::Lorem.sentence(word_count: 2),
          "status"=>1, 
          "art_type"=>2, 
          "description"=>Faker::Lorem.sentence(word_count: 3), 
          "folder_id"=>1
        }
    }
  end

end