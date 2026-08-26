require 'spec_helper'

describe Solution::ArticlesController do
  include SolutionsHelper
  include S3Helper
  include AttachmentHelper
  include APIAuthHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @user_1 = create_dummy_customer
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

  it "should get response of an article successfully" do
    stub_attachment_virus_check
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    article_with_attachments = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id,
      :user_id => @agent.id, :status => "2", :art_type => "1",
      :attachments => { :resource => file, :description => Faker::Lorem.characters(number: 10)}
    } )
    get :show, params: { :id => article_with_attachments.id, :category_id => @test_category.id, :folder_id => @test_folder.id }, :format => 'json'
    response.body.should =~ /#{article_with_attachments.title}/   
  end

  it "should response error if user doesn't have privilege to login" do 
    session = UserSession.find
    session.destroy
    log_in(@user)
    get :show, params: { :id => @test_article.id, :category_id => @test_category.id, :folder_id => @test_folder.id }, :format => 'json'
    result = parse_json(response)
    result["access_denied"].should eql true
    UserSession.find.destroy
  end

  it "should not show article to restricted agent" do
    UserSession.find.destroy
    restricted_agent = add_agent(@account, {
                                              name: Faker::Lorem.characters(number: 30),
                                              email: Faker::Internet.email,
                                              active: 1,
                                              role: 1,
                                              agent: 1,
                                              role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id.to_s]
                                            }
                                          )
    restricted_agent.privileges = 1
    restricted_agent.save
    log_in(restricted_agent)
    get :show, params: { :id => @test_article.id, :category_id => @test_category.id, :folder_id => @test_folder.id }, :format => 'json'
    response.status.should eql 401 # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
    result = parse_json(response)
    result["require_login"].should eql true
    UserSession.find.destroy    
  end

  it "should create a new solution article" do
    now = (Time.now.to_f*1000).to_i
    name = Faker::Name.name
    post :create, format: :json, params: { :solution_article => {:title => "#{name}",
      :tags => {:name => "new"},
      :description => "#{Faker::Lorem.sentence(word_count: 3)}" ,:folder_id => @test_folder.id, :status => 2, :art_type => 1}
    }, headers: { :content_type => 'application/json' }
    @account.solution_articles.find_by(title: name).should be_an_instance_of(Solution::Article)
  end

  it "should redirect to new page if article create fails" do 
    post :create, params: { :solution_article => {:description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id, :status => 2, :art_type => 1},
                                        :tags => {:name => ""}}, :format => 'json'
    result = parse_json(response)
    result["title"].should eql ["can't be blank", "is too short (minimum is 3 characters)"]   
  end

  it "should update a solution article" do
    name = Faker::Name.name   
    put :update, format: :json, params: { :id => @test_article.id, 
                   :solution_article => {:title => "#{name}",
                                          :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                                          :folder_id => "#{@test_folder.id}",
                                          :status => "2",
                                          :art_type => "1"
                                          },
                    :tags => {:name => ""},
                    :category_id => @test_category.id,
                    :folder_id => @test_folder.id
                  }, headers: { :content_type => 'application/json' }
    @test_article.reload.title.should be_eql(name)
    @account.solution_articles.find_by(title: name).should be_an_instance_of(Solution::Article)
  end

  it "should response error if solution article update fails" do
    name = Faker::Name.name   
    put :update, format: :json, params: { :id => @test_article.id, 
                   :solution_article => {:title => nil,
                                          :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                                          :folder_id => "#{@test_folder.id}",
                                          :status => "2",
                                          :art_type => "1"
                                          },
                    :tags => {:name => ""},
                    :category_id => @test_category.id,
                    :folder_id => @test_folder.id
                  }, headers: { :content_type => 'application/json' }
    response.status.should eql 422
    result = parse_json(response)
    result["title"].should eql ["can't be blank", "is too short (minimum is 3 characters)"]
  end

  it "should response error if deactive agent update solution article" do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    name = Faker::Name.name 
    user = add_test_agent(@account)
    user.deleted = true
    user.save
    put :update, format: :json, params: { :id => @test_article.id, 
                   :solution_article => {:title => "#{name}",
                                          :description => "#{Faker::Lorem.sentence(word_count: 3)}",
                                          :folder_id => "#{@test_folder.id}",
                                          :status => "2",
                                          :art_type => "1",
                                          :user_id => user.id
                                          },
                    :tags => {:name => ""},
                    :category_id => @test_category.id,
                    :folder_id => @test_folder.id
                  }, headers: { :content_type => 'application/json' }
    result = parse_json(response)
    result["errors"].should eql "user should be an active agent"
    user.destroy
  end

  it "should not response article if user is in logged out state" do     
    session = UserSession.find
    session.destroy
    get :show, params: { :id => @test_article.id, :category_id => @test_category.id, :folder_id => @test_folder.id }, :format => 'json' 
    response.status.should eql 401 # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
    result = parse_json(response)
    result["require_login"].should eql true 
  end


  describe "Modified at column" do

    it "should be same as updated at while creating a new article" do
      name = Faker::Lorem.characters(number: 30)
      post :create, format: :json, params: { solution_article: {title: name,
        description: Faker::Lorem.sentence(word_count: 3) , folder_id: @test_folder.id, status: 2, art_type: 1},
        tags: {name: "new"}
        }, headers: { content_type: 'application/json' }
      article = @account.solution_articles.find_by(title: name)
      article.modified_at.should_not be_nil
    end

    it "should be modified when title changes" do
      old_modified_at = @test_article2.modified_at
      put :update, format: :json, params: { id: @test_article2.id,
                    solution_article: { title: "Title Changed #{Time.now.to_i}" },
                    tags: {name: ""},
                    category_id: @test_category.id,
                    folder_id: @test_folder.id
                  }, headers: { content_type: 'application/json' }
      article = @account.solution_articles.find(@test_article2.id)
      old_modified_at.should_not eq article.modified_at
    end

    it "should be modified when description changes" do
      old_modified_at = @test_article2.modified_at
      put :update, format: :json, params: { id: @test_article2.id,
                    solution_article: { description: Faker::Lorem.sentence(word_count: 2) },
                    tags: {name: ""},
                    category_id: @test_category.id,
                    folder_id: @test_folder.id
                  }, headers: { content_type: 'application/json' }
      article = @account.solution_articles.find(@test_article2.id)
      old_modified_at.should_not eq article.modified_at
    end

    it "should not change modified at when author update" do
      article = create_article({title: "sample title", description: "sample description", folder_id: @test_folder.id, user_id: @agent.id, status: 2, art_type: 1})
      old_modified_at = article.modified_at.to_i
      put :update, format: :json, params: { id: article.id,
                    solution_article: { user_id: @account.agents.last.user_id },
                    category_id: article.folder.category_id,
                    folder_id: article.folder_id
                  }, headers: { content_type: 'application/json' }
      old_modified_at.should eq article.reload.modified_at.to_i
    end

  end
  
  it "should verify the Creator of the article" do
    name = Faker::Name.name
    post :create, params: { solution_article: {  title: name,
                                       description: Faker::Lorem.sentence(word_count: 3),
                                       folder_id: @test_folder.id,
                                       status: 2,
                                       art_type: 1
                                    },
                  tags: { name: 'new' }}, :format => 'json'
    @article = assigns(:article)
    get :show, params: { id: @article.id }, :format => 'json'
    result = parse_json(response)
    result["article"]["user_id"].should eql @article.user.id
    response.code.should == "200"
  end

  it "should update the Last Modified User of the article" do
    put :update, params: { id: @test_article.id, :folder_id => @test_folder.id, :category_id => @test_category.id,
                 solution_article: { description: "#{Faker::Lorem.sentence(word_count: 4)}" }}, :format => 'json'
    get :show, params: { id: @test_article.id }, :format => 'json'
    result = parse_json(response)
    result["article"]["modified_by"].should eql @test_article.user.id
    response.code.should == "200"
  end

  it "should update the Last Modified User when status is updated" do
    put :update, params: { id: @test_article2.id, :folder_id => @test_folder.id, :category_id => @test_category.id,solution_article: { status: 1 }}, :format => 'json'
    response.code.should == "200"
    get :show, params: { id: @test_article2.id }, :format => 'json'
    result = parse_json(response)
    result["article"]["modified_by"].should eql @test_article.user.id
    response.code.should == "200"
  end

  it "should delete a solution article" do
    title = @test_article.title
    delete :destroy, params: { :id => @test_article.id, :category_id => @test_category.id, :folder_id => @test_folder.id }, :format => 'json' 
    @account.solution_articles.find_by(title: title).should be_nil
  end

end
