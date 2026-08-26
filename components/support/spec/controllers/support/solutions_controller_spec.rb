require 'spec_helper'

describe Support::SolutionsController do
  include SolutionsHelper
  include MobileHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @now = (Time.now.to_f*1000).to_i
    @test_category = create_category( {:name => "category #{Faker::Name.name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
    @test_category2 = create_category( {:name => "category2 #{Faker::Name.name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
    @test_folder1 = create_folder( {:name => "folder1 #{Faker::Name.name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
      :category_id => @test_category.id } )
    @test_folder2 = create_folder( {:name => "folder2 visible to agents #{Faker::Name.name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 3,
      :category_id => @test_category.id } )
    @test_folder3 = create_folder( {:name => "folder3 visible to logged in customers#{Faker::Name.name} ", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 2,
      :category_id => @test_category.id } )
    @test_article1 = create_article( {:title => "article1 #{Faker::Name.name}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder1.id, 
      :status => "2", :art_type => "1", :user_id => "#{@agent.id}"  } )
    @test_article2 = create_article( {:title => "article2 #{Faker::Name.name} with status as draft", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder1.id, 
      :status => "1", :art_type => "1", :user_id => "#{@agent.id}"  } )
    @account.features.open_solutions.create
  end

  it "should show folder without logging in" do
    get 'index'
    response.should render_template("support/solutions/index")
    response.body.should =~ /folder1/
  end

  it "should not show folder without logging in while open solution feature is disabled" do
    @account.reload
    @account.reset_feature_from_cache_variable
    @account.features.open_solutions.destroy
    get 'index'
    response.body.should_not =~ /folder3 visible to logged in customers/
    response.should redirect_to(login_url)    
  end

  it "should not show folder without logging in" do
    @account.reload
    @account.reset_feature_from_cache_variable
    @account.features.open_solutions.destroy
    get 'index'
    response.body.should_not =~ /folder2 visible to agents/
    response.should redirect_to(login_url)    
  end

  it "should not show solutions" do
    @account.reload
    @account.reset_feature_from_cache_variable
    @account.features.open_solutions.destroy
    get 'index'
    response.body.should_not =~ /Solutions/ 
    response.should redirect_to(login_url)    
  end

  it "should show category" do
    log_in(@user)
    get 'index'
    response.body.should =~ /category/
    response.should render_template("support/solutions/index")
  end

  it "should show folder" do
    log_in(@user)
    get 'index'
    response.should render_template("support/solutions/index")
    response.body.should =~ /folder1/
  end

  it "should show folder visible to logged in customers" do
    log_in(@user)
    get 'index'
    response.should render_template("support/solutions/index")
    response.body.should =~ /folder3 visible to logged in customers/
  end

  it "should show article" do
    log_in(@user)
    get 'index'
    response.should render_template("support/solutions/index")
    response.body.should =~ /article1/
  end

  context 'when any special characters are given in the article title or description' do
    it 'responds with same special characters' do
      log_in(@user)
      article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: @test_folder1.id, art_type: 1, source: 1)
      get 'index'
      response.should render_template('support/solutions/index')
      escaped_title = CGI.escapeHTML(article.title)
      expect(response.body).to include(escaped_title)
    end
  end

  it "should not show folder visible to agents" do
    log_in(@user)
    get 'index'
    response.body.should_not =~ /folder2 visible to agents/
    response.should render_template("support/solutions/index")
  end

  it "should not show article with status as draft" do
    log_in(@user)
    get 'index'
    response.body.should_not =~ /article2 with status as draft/
    response.should render_template("support/solutions/index")
  end

  it "should render show page of test category" do 
    log_in(@user)
    get 'show', params: { :id => @test_category.id }
    expect(response.body).to include(CGI.escapeHTML(@test_category.name))
    expect(response.body).not_to include(CGI.escapeHTML(@test_category2.name))
    response.should render_template("support/solutions/show")
  end

  context "Mobile API" do
    before(:each) do
      api_login
      @request.env['HTTP_AUTHORIZATION'] =  ActionController::HttpAuthentication::Basic.encode_credentials(@user.mobile_auth_token,"X")
    end

    it "should respond with categories index JSON" do
      get :index
      expect(response).to be_successful
      (JSON.parse(response.body).first.keys & ["category"]).should be_eql(["category"])
    end

    it "should respond only visible categories/folders index to requester" do
      get :index, format: 'nmobile'
      expect(response).to be_successful
      categories = JSON.parse(response.body)
      flag1,flag2,flag3 = false,false,false
      categories.each do |ct|
        if ct["category"]["id"] == @test_category.id
          folder_ids = ct["category"]["public_folders"].map {|folder| folder["id"]}
          flag1 = true if folder_ids.include?(@test_folder1.id)
          flag2 = true if !folder_ids.include?(@test_folder2.id)
          flag3 = true if folder_ids.include?(@test_folder3.id)
          break
        end
      end
      (flag1 && flag2 && flag3).should eql true
    end

  end

  context "when api call" do
    it "responds with JSON data" do
      expected_keys = %w(id name description created_at updated_at position is_default public_folders additional_data workspace_id deleted)
      log_in(@user)
      get :index, :format => 'json'
      expect(response).to have_http_status(:success)
      json_response = JSON.parse response.body
      expect(json_response[0]["category"].keys).to match_array(expected_keys)
    end
  end
end
