require 'spec_helper'

describe Solution::ArticlesController do
  include SolutionsHelper
  include S3Helper
  include APIAuthHelper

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
    @status = "#{Solution::Constants::STATUS_KEYS_BY_TOKEN[:published]}"
    @art_type = "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}"
  end

  before(:each) do
    log_in(@agent)
    stub_s3_writes
  end

  describe "#create" do

    it "should create a new solution article" do
      name = Faker::Lorem.characters(number: 30)
      expect_any_instance_of(Solution::Article).to receive(:increment_version).at_least(:once)
	    post :create, format: :json, params: { solution_article: { title: name,
	      									  description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
	      									  folder_id: @test_folder.id,
	      									  status: @status,
	      									  art_type: @art_type },
	      				tags: { name: 'new' },
	      				category_id: @test_category.id,
                folder_id: @test_folder.id
	    }, headers: { content_type: 'application/json' }
      @account.solution_articles.find_by(title: name).should be_an_instance_of(Solution::Article)
	  end

    it "should truncate object data attribute if it contains baseX encryption" do
      name = Faker::Lorem.characters(number: 30)
      post :create, format: :json, params: { solution_article: { title: name,
                      description: '<object width=400 data=data:text/html;base64,PHN2Zy9vbmxvYWQ9YWxlcnQoMSk+></object>',
                      folder_id: @test_folder.id,
                      status: @status,
                      art_type: @art_type },
                      category_id: @test_category.id,
                      folder_id: @test_folder.id
                    }, headers: { content_type: 'application/json' }
      assigns[:article].description.should_not =~ /data/   
    end

	it "should response error if article create fails" do 
	    post :create, format: :json, params: { solution_article: { description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
	      									  folder_id: @test_folder.id,
	      									  status: @status,
	      									  art_type: @art_type },
	      				tags: { name: 'new' },
	      				category_id: @test_category.id,
                folder_id: @test_folder.id
      }, headers: { :content_type => 'application/json' }
      result = parse_json(response)
      result["title"].should eql ["can't be blank", "is too short (minimum is 3 characters)"]  
      response.code.should eql "422"
	end

	it "should update a solution article" do
	    put :update, format: :json, params: { :id => @test_article.id, 
	                   :solution_article => {:title => "Edited name",
	                                          :description => "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>",
	                                          :folder_id => "#{@test_folder.id}",
	                                          :status => @status,
	                                          :art_type => @art_type
	                                          },
	                    :tags => {:name => ""},
	                    :category_id => @test_category.id,
                      :folder_id => @test_folder.id
	    }, headers: { :content_type => 'application/json' }
	    @test_article.reload.title.should be_eql("Edited name")    
	end

  end

  describe "Itil - Modified at column" do

    it "should be modified when title changes" do
     old_modified_at = @test_article2.modified_at
	   put :update, format: :json, params: { id: @test_article2.id,
	                  solution_article: {title: "Title Changed #{Time.now.to_i}"},
	                  tags: {name: ""},
	                  category_id: @test_category.id,
                    folder_id: @test_folder.id
	   }, headers: { content_type: 'application/json' }
     old_modified_at.should_not eq @test_article2.reload.modified_at
    end

    it "should be modified when description changes" do
      test_article = nil
      Timecop.freeze(Time.zone.now - 1.day) do
        test_article = create_article( {title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: @test_folder.id,
        user_id: @agent.id, status: "2", art_type: "1" } )
      end
      old_modified_at = test_article.modified_at
      put :update, format: :json, params: { id: test_article.id,
	                   solution_article: {description: "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>"},
	                   tags: {name: ""},
	                   category_id: @test_category.id,
                     folder_id: @test_folder.id
	    }, headers: { content_type: 'application/json' }
      test_article.reload
      old_modified_at.should_not eq test_article.modified_at
    end
  end
 
end