# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Solutions::FoldersController do
  include SolutionsHelper
  include APIAuthHelper

  setup :activate_authlogic

  before_all do
    @user = create_dummy_customer
    @test_category = create_category( {name: "category #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
    @test_folder = create_folder( {name: "folder1 #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1, category_id: @test_category.id } )
  end

  before(:each) do
    log_in(@user)
  end

  it 'should display record not found with invalid folder' do
    get :show, params: { id: -1 }
    expect(response).to have_http_status(:not_found)
  end

  it 'should display the folder' do
    get :show, params: { id: @test_folder.id }, format: :json
    result = parse_json(response)
    result['folder']['id'].should be_eql @test_folder.id
    result['folder']['name'].should be_eql @test_folder.name
    expect(response).to have_http_status(:ok)
  end

  it 'should not able to access folder of category which is not selected to visible in secondary portal' do
    begin
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      portal.save(validate: false)
      allow_any_instance_of(Support::Solutions::FoldersController).to receive(:main_portal?).and_return(false)
      allow_any_instance_of(Support::Solutions::FoldersController).to receive(:current_portal).and_return(portal)
      get :show, params: { id: @test_folder.id }
      response.body.should =~ /#{I18n.t(:'wrong_portal.title')}/
      response.body.should =~ /#{I18n.t(:'wrong_portal.content_not_available')}/
    end
  end
end
