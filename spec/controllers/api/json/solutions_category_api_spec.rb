require 'spec_helper'

RSpec.describe Solution::CategoriesController do
  include APIAuthHelper
  include SolutionsHelper

  before_all do
    @user = create_dummy_customer
  end

  before(:each) do
    request.host = @account.full_domain
    http_login(@agent)
  end

  it "should be able to create a solution category" do
    params = solution_category_api_params
    post :create, format: :json, params: params, headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = (response.status === 201)  && compare_api_keys(result["category"].keys,APIHelper::SOLUTION_CATEGORY_ATTRIBS)
    expected.should be(true)

  end
  it "should be able to update a solution category" do
    solution_category = create_category({ name: unique_solution_category_name('sol_cat_api_json'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    put :update, format: :json, params: { :id => solution_category.id, :solution_category => {:description => Faker::Lorem.paragraph }}
    
    response.status.should === 200

  end
  it "should be able to view a solution category" do
    solution_category = create_category({ name: unique_solution_category_name('sol_cat_api_json'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })

    get :show, format: :json, params: { :id => solution_category.id }
    result = parse_json(response)

    expected = (response.status === 200) &&  compare_api_keys(result["category"].keys-["folders"],APIHelper::SOLUTION_CATEGORY_ATTRIBS)
    expected.should be(true)
  end
  it "should be able to view all solution categories" do
    create_category({ name: unique_solution_category_name('sol_cat_api_json'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    create_category({ name: unique_solution_category_name('sol_cat_api_json'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })

    get :index, format: :json
    result = parse_json(response)
    expected = (response.status === 200)  && compare_api_keys(result.first["category"].keys-["folders"],APIHelper::SOLUTION_CATEGORY_ATTRIBS)
    expected.should be(true)
  end
  it "should be able to delete a solution category" do
    solution_category = create_category({ name: unique_solution_category_name('sol_cat_api_json'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })

    delete :destroy, format: :json, params: { :id => solution_category.id }

    expected = (response.status === 200)
    expected.should be(true)
  end
  #negative condition check.
  #For Freshservice
  it "should not create a forum solution without a name" do
    post :create, format: :json, params: {:solution_category => { :description=>Faker::Lorem.paragraph }}, headers: { content_type: 'application/json' }
    #currently no error handling for json. change this once its implemented.
    response.status.should == 422
  end

    def solution_category_api_params
      { :solution_category=> {:name => Faker::Lorem.words(number: 10).join(" "),
          :description => Faker::Lorem.paragraph }
      }
    end

end
