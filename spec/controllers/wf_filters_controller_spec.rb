require 'spec_helper'

describe Wf::FilterController do
  include WfFilterHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it "should list only accessible filters in index action" do
    get :index
    filters = scoper.my_ticket_filters(get_admin)
    filters.each do |filter|
      response.body.should =~ /#{filter.name}/
    end
  end

  it "should update a filter" do
    filter = create_filter(WfFilterHelper::PARAMS1)
    @request.cookies['filter_name'] = filter.id
    params = WfFilterHelper::PARAMS2.merge('id' => filter.id)
    put :update_filter, params: params
    filter.reload
    check_filter_equality filter, params
  end

  it "should update a filter through mobile request" do
    filter = create_filter(WfFilterHelper::PARAMS1)
    @request.cookies['filter_name'] = filter.id
    params = WfFilterHelper::PARAMS2.merge('id' => filter.id)
    put :update_filter, params: params, format: :nmobile
    expect(response.body).to include("{\"success\":true}")
    filter.reload
    check_filter_equality filter, params
  end

  it "should save a new filter" do
    filter_name = Faker::Name.name
    params = WfFilterHelper::PARAMS1.merge('filter_name' => filter_name)
    params[:visibility] = params[:custom_ticket_filter]["visibility"].symbolize_keys
    post :save_filter, params: params
    filter = scoper.find_by(name: filter_name)
    check_filter_equality filter, params
  end

    it "should save a new filter through mobile request" do
    filter_name = Faker::Name.name
    params = WfFilterHelper::PARAMS1.merge('filter_name' => filter_name)
    params[:visibility] = params[:custom_ticket_filter]["visibility"].symbolize_keys
    post :save_filter, params: params, format: :nmobile
    filter = scoper.find_by(name: filter_name)
    check_filter_equality filter, params
  end

  it "should delete a filter" do
    filter = create_filter(WfFilterHelper::PARAMS1)
    delete :delete_filter, params: { :id => filter.id }
    expect { filter.reload }.to raise_error(ActiveRecord::RecordNotFound)
    flash[:notice].should be_eql(I18n.t(:'flash.filter.delete_success'))
  end

  it "should delete a filter through mobile request" do
    filter = create_filter(WfFilterHelper::PARAMS1)
    delete :delete_filter, params: {:id => filter.id }, format: :nmobile
    expect { filter.reload }.to raise_error(ActiveRecord::RecordNotFound)
    expect(response.body).to include("{\"success\":true}")
  end

  it "should deny permission for users who doesnt have access" do
    user = create_dummy_customer
    log_in(user)

    params = WfFilterHelper::PARAMS1
    params[:custom_ticket_filter]['visibility']['user_id'] = get_admin.id
    params[:skip_current_user_visibility] = true
    filter = create_filter(params)
    
    @request.cookies['filter_name'] = filter.id
    put :update_filter, params: WfFilterHelper::PARAMS1.merge('id' => filter.id)
    flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))

    delete :delete_filter, params: { :id => filter.id }
    flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
  end
#Negative

  it "should not save a new filter with errors" do
    params = WfFilterHelper::PARAMS1.merge('filter_name' => nil)
    params[:visibility] = params[:custom_ticket_filter]["visibility"].symbolize_keys
    expect{post :save_filter, params: params}.to raise_error(ActionController::UrlGenerationError) 
  end

  it "should privileges manage_agents is false" do
    user = add_agent(@account, {email: Faker::Internet.email, active: 1,
      role_ids: [@account.roles.find_by(name: SpecConstants::AGENT).id]})
    log_in(user)
    filter_name = Faker::Name.name
    params = WfFilterHelper::PARAMS1.merge('filter_name' => filter_name)
    params[:visibility] = params[:custom_ticket_filter]["visibility"].symbolize_keys
    post :save_filter, params: params
    flash[:notice].should be_eql(I18n.t(:'flash.filter.save_success'))
  end

  private
  
    def scoper
      @account.ticket_filters
    end

end