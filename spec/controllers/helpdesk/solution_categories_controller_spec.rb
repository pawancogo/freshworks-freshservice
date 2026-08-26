require 'spec_helper'

RSpec.describe Solution::CategoriesController do
  include SolutionsHelper
  include APIAuthHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @now = (Time.now.to_f*1000).to_i
    @test_category = create_category({ name: unique_solution_category_name('hd_sol_cat_spec_1'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    @test_category2 = create_category({ name: unique_solution_category_name('hd_sol_cat_spec_2'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    @test_category3 = create_category({ name: unique_solution_category_name('hd_sol_cat_spec_3'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    @test_default_category = create_category({ name: unique_solution_category_name('hd_sol_cat_spec_default'), description: Faker::Lorem.sentence(word_count: 3), is_default: true })
  end

  before(:each) do
    login_admin
  end

  it "should redirect user with no privilege to login" do 
    session = UserSession.find
    session.destroy
    log_in(@user)
    get :show, params: { :id => @test_category.id }, :format => 'json'
    response.status.should eql 403 # Updated after v1_api_error_code flag cleanup - now returns 403 instead of 200
    result = parse_json(response)
    result["access_denied"].should eql true 
    UserSession.find.destroy
  end

  it "should response error if category create fails" do 
    post :create, params: { :solution_category => {:description => "#{Faker::Lorem.sentence(word_count: 3)}"}}, :format => 'json'
    result = parse_json(response)
    result["name"].should be_eql ["can't be blank"]
  end

  it "should not show categories to restricted agent" do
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
    get :show, params: { :id => @test_category.id }, :format => 'json'
    response.status.should eql 401 # Updated after v1_api_error_code flag cleanup - now returns 401 instead of 200
    result = parse_json(response)
    result["require_login"].should eql true 
    UserSession.find.destroy
  end

  it "should response error if category update fails" do 
    put :update, params: { id: @test_category.id, solution_category: { name: nil,
        description: "#{Faker::Lorem.sentence(word_count: 3)}"
        } }, format: 'json'
    response.status.should eql 422
    result = parse_json(response)
    result["name"].should be_eql ["can't be blank"]                        
  end

  it "should create a new solution category" do
    name = Faker::Lorem.characters(number: 30)
    post :create, params: { :solution_category => {:name => name,
                                       :description => "#{Faker::Lorem.sentence(word_count: 3)}"
                                      }}, :format => 'json'

    @account.solution_categories.find_by(name: name).should be_an_instance_of(Solution::Category)
  end

  it "should delete a solution category" do
    expect_any_instance_of(Solution::Category).to receive(:increment_version).at_least(:once)
    delete :destroy, params: { :id => @test_category.id }, :format => 'json'
    @account.solution_categories.find_by(name: @test_category.name).should be_nil
  end

end