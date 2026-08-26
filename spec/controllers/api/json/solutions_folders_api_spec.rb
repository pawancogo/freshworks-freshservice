require 'spec_helper'

RSpec.describe Solution::FoldersController do
  include APIAuthHelper
  include SolutionsHelper
  include Itil::ItilModuleHelper

  before_all do
    @user = create_dummy_customer
    @solution_category = create_category({ name: unique_solution_category_name('sol_folders_api'), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
    # @new_company = FactoryBot.build(:company, :name => Faker::Name.name)
    # @new_company.save
    # @new_company.reload
  end

  before(:each) do
    request.host = @account.full_domain
    http_login(@agent)
    allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
  end

  it "should be able to create a solution folder" do
    params = solution_folder_api_params
    post :create, format: :json, params: params.merge!(:category_id=>@solution_category.id), headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = (response.status === 201) && compare_api_keys(result["folder"].keys,APIHelper::SOLUTION_FOLDER_ATTRIBS)
    expected.should be(true)
  end
  it "should be able to update a solution folder" do
    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
     :category_id => @solution_category.id } ) 
    put :update, format: :json, params: { :id => @test_folder.id, :category_id=>@solution_category.id, :solution_folder => {:description => Faker::Lorem.paragraph }}
    response.status.should === 200
  end
  it "should be able to view a solution folder" do
    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
     :category_id => @solution_category.id } )
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", 
      :folder_id => @test_folder.id, :user_id => @agent.id, :status => "2", :art_type => "1" } )
    get :show, format: :json, params: { :category_id => @solution_category.id, :id=>@test_folder.id }
    result = parse_json(response)
    expected = (response.status === 200) && compare_api_keys(result["folder"].keys - ["articles"], APIHelper::SOLUTION_FOLDER_ATTRIBS) && (result["folder"]["articles"].first.keys - APIHelper::SOLUTION_ARTICLE_ATTRIBS - %w(tags folder version_id)).empty?
    expected.should be(true)
  end
  it "should be able to delete a solution folder" do
    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
     :category_id => @solution_category.id } )
    delete :destroy, format: :json, params: { :category_id => @solution_category.id, :id=>@test_folder.id }
    response.status.should === 200
  end

  it "For Departments - should create folder with visibility being selected departments" do
    department = create_itil_department
    params = solution_folder_api_params
    params["solution_folder"]["visibility"] = 4
    params["solution_folder"].merge!({ "department_folders_attributes" => { "department_id" => "#{department.id}" } })
    post :create, format: :json, params: params.merge!(:category_id=>@solution_category.id), headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = (response.status === 201) && compare_api_keys(result["folder"].keys,APIHelper::SOLUTION_FOLDER_ATTRIBS)
    department_id = @account.folders.find_by(name: params["solution_folder"]["name"] ).departments.first.id
    expected.should be(true)
    department_id.should be(department.id)
  end

  def solution_folder_api_params
    {
      "solution_folder"=>{
        "name"=>Faker::Lorem.sentence(word_count: 3), 
        "visibility"=>1, 
        "description"=>Faker::Lorem.sentence(word_count: 3)
      }
    } 
  end

  def solution_folder_params_with_company_visibility
    params = solution_folder_api_params
    params["solution_folder"]["visibility"] = 4
    customer_id = { "customer_folders_attributes" => { "customer_id" => "#{@new_company.id}" } }
    params["solution_folder"].merge!(customer_id)
    params
  end
end
