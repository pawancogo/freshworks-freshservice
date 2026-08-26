require 'spec_helper'

describe Solution::ArticlesController do
  include GroupHelper
  include SolutionsHelper
  include S3Helper
  include APIAuthHelper
  include RolesHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @now = (Time.now.to_f*1000).to_i
    @test_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
      :category_id => @test_category.id } )
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id,
      :user_id => @agent.id, :status => "2", :art_type => "1" } )
    @test_article2 = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id,
      :user_id => @agent.id, :status => "2", :art_type => "1" } )
  end

  before(:each) do
    log_in(@agent)
    stub_s3_writes
  end

  describe "Modified at column" do
    it "should be modified when title changes" do
      @test_article2.update_column(:modified_at, 2.days.ago)
     old_modified_at = @test_article2.reload.modified_at
	   put :update, format: :json, params: { id: @test_article2.id,
	                  solution_article: {title: "Title Changed #{Time.now.to_i}"},
	                  tags: {name: ""},
	                  category_id: @test_category.id,
                    folder_id: @test_folder.id
	   }, headers: { content_type: 'application/json' }
	   old_modified_at.should_not eq @test_article2.reload.modified_at
    end

    it "should be modified when description changes" do
      @test_article.update_column(:modified_at, 2.days.ago)
      old_modified_at = @test_article.reload.modified_at
      put :update, format: :json, params: { id: @test_article.id,
	                   solution_article: { description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" },
	                   tags: {name: ""},
	                   category_id: @test_category.id,
                     folder_id: @test_folder.id
	    }, headers: { content_type: 'application/json' }
      old_modified_at.should_not eq @test_article.reload.modified_at
    end
  end

  describe "#solution folder api spec" do

  	before_all do
	    @solution_category = create_category({ name: unique_solution_category_name('helpdesk_articles_api'),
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
	    post :create, format: :json, params: params.merge!(:category_id=>@solution_category.id, :tags => {:name => "new"}), headers: { :content_type => 'application/json' }
	    result = parse_json(response)
	    expected = (response.status === 201) && (result["article"].keys - APIHelper::SOLUTION_ARTICLE_ATTRIBS - ["version_id"]).empty?
	    expected.should be(true)
	  end
	  it "should be able to update a solution article" do
	    params = article_api_params
	    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
	      :folder_id => @solution_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
	    put :update, format: :json, params: params.merge!(:category_id=>@solution_category.id,:folder_id=>@solution_folder.id,:id=>@test_article.id,
	      :tags => {:name => "new"}), headers: { :content_type => 'application/json' }
	    result = parse_json(response)
	    expected = (response.status === 200) && (result["article"].keys - APIHelper::SOLUTION_ARTICLE_ATTRIBS - ["version_id"]).empty?
	    expected.should be(true)
	  end
	  it "should be able to view a solution article" do
	    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
	      :folder_id => @solution_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
	    get :show, format: :json, params: { :category_id=>@solution_category.id,:folder_id=>@solution_folder.id,:id => @test_article.id }
	    result = parse_json(response)
	    expected = (response.status === 200) && (result["article"].keys - APIHelper::SOLUTION_ARTICLE_ATTRIBS - ["version_id"]).empty?
	    expected.should be(true)
	  end

	  #negative checks
	  it "should not be able to create a solution article without title" do
	  	params = {"solution_article"=> { "description"=>Faker::Lorem.sentence(word_count: 3), "folder_id"=>@solution_folder.id}}
	    post :create, format: :json, params: params.merge!(:category_id=>@solution_category.id, :tags => {:name => "new"}), headers: { :content_type => 'application/json' }
	    response.status.should === 422
	  end

    it "should be able to create a solution article when unpermitted params sent" do
      params = article_api_params
      params[:category_id] = @solution_category.id
      params[:solution_article][:invalid_key] = Faker::Name.name
      post :create, format: :json, params: params, headers: { content_type: 'application/json' }
      expect(response.status).to eq(201)
    end
  end

  describe "#Group scoped folder cases" do

    before_all do
      #group scoped folder
      folder_group = create_group(@account, { name: Faker::Name.name })
      @incorrect_group_folder = create_folder({
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: 1,
        category_id: @test_category.id,
        managing_group_folder_attributes: { group_ids: [folder_group.id.to_s] }
      })
      #group scoped agent
      role_params = { name: Faker::Name.name, privilege_list: ["publish_solution"], modules_scope: {"solutions_scope" => "15"} }
      role = create_role(role_params)
      group = create_group(@account, { name: Faker::Name.name })
      @correct_group_folder = create_folder({
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: 1,
        category_id: @test_category.id,
        managing_group_folder_attributes: { group_ids: [group.id.to_s] }
      })
      @group_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id], group_id: group.id)
    end

    it "should allow agent with group access to create a solution in a folder assigned to his group" do
      log_in(@group_agent)
      name = Faker::Lorem.sentence(word_count: 3)
      post :create, format: :json, params: { solution_article: { title: name,
                                          description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" ,
                                          folder_id: @correct_group_folder.id, 
                                          status: "#{Solution::Article::STATUS_KEYS_BY_TOKEN.values.sample}", 
                                          art_type: "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}"
                                        },
                                        category_id: @test_category.id,
                                        folder_id: @correct_group_folder.id
      }, headers: { :content_type => 'application/json' }
      @account.solution_articles.find_by(title: name).should be_an_instance_of(Solution::Article)
    end

    it "should not allow agent with group access to create a solution in a folder not assigned to his group" do
      log_in(@group_agent)
      post :create, format: :json, params: { solution_article: { title: Faker::Lorem.sentence(word_count: 3),
                                          description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" ,
                                          folder_id: @incorrect_group_folder.id, 
                                          status: "#{Solution::Article::STATUS_KEYS_BY_TOKEN.values.sample}", 
                                          art_type: "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}"
                                        },
                                        category_id: @test_category.id,
                                        folder_id: @incorrect_group_folder.id
      }, headers: { :content_type => 'application/json' }
      response.status.should eql 403 # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
      result = parse_json(response)
      result["access_denied"].should eql true
    end

    it "should allow agent with group access to update a solution in a folder assigned to his group" do
      log_in(@group_agent)
      @test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", 
        folder_id: @correct_group_folder.id, user_id: @agent.id, status: "2", art_type: "1" } )
      put :update, format: :json, params: {
        id: @test_article.id,
        solution_article: {
          title: "Edited name",
          description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" ,
          folder_id: @correct_group_folder.id, 
          status: "#{Solution::Article::STATUS_KEYS_BY_TOKEN.values.sample}", 
          art_type: "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}"
        },
        category_id: @test_category.id,
        folder_id: @correct_group_folder.id
      }, headers: { :content_type => 'application/json' }
      @test_article.reload.title.should be_eql("Edited name")
    end

    it "should not allow agent with group access to update a solution in a folder not assigned to his group" do
      log_in(@group_agent)
      @test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", 
        folder_id: @incorrect_group_folder.id, user_id: @agent.id, status: "2", art_type: "1" } )
      put :update, format: :json, params: {
        id: @test_article.id,
        solution_article: {
          title: Faker::Lorem.sentence(word_count: 3),
          description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" ,
          folder_id: @incorrect_group_folder.id, 
          status: "#{Solution::Article::STATUS_KEYS_BY_TOKEN.values.sample}", 
          art_type: "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}"
        },
        category_id: @test_category.id,
        folder_id: @incorrect_group_folder.id
      }, headers: { :content_type => 'application/json' }
      response.status.should eql 403 # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
      result = parse_json(response)
      result["access_denied"].should eql true
    end

    it "should allow agent with group access to delete a solution in a folder assigned to his group" do
      log_in(@group_agent)
      @test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", 
        folder_id: @correct_group_folder.id, user_id: @agent.id, status: "2", art_type: "1" } )
      delete :destroy, params: { id: @test_article.id, folder_id: @correct_group_folder.id, category_id: @test_category.id }
      response.status.should === 302
    end

    it "should not allow agent with group access to delete a solution in a folder not assigned to his group" do
      log_in(@group_agent)
      @test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", 
        folder_id: @incorrect_group_folder.id, user_id: @agent.id, status: "2", art_type: "1" } )
      delete :destroy, params: { id: @test_article.id, folder_id: @incorrect_group_folder.id, category_id: @test_category.id }
      flash = I18n.t('flash.general.access_denied')
      session["flash"]["flashes"]["notice"].should =~ /#{flash}/
    end
  end

  def article_api_params
    {
      solution_article: {
          title: Faker::Lorem.sentence(word_count: 2),
          status: 1, 
          art_type: 2, 
          description: Faker::Lorem.sentence(word_count: 3), 
          folder_id: @solution_folder.id
        }
    }
  end


end