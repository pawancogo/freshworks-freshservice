require 'spec_helper'

describe Support::Mobile::SettingsController do
  include MobileHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end
  
  it "should mobile_pre_loader with currency_symbol" do
    get :mobile_pre_loader
    expect(response).to be_successful
    response.body.should =~ /#{@account.currency_symbol}/ 
  end

  it "should return current account POD's iris host" do
    get :mobile_configurations
    expect(json_response['config_meta'].keys).to include('iris_notification_url')
    expect(json_response['config_meta']['iris_notification_url']).to eq(IrisNotificationsConfig['host'])
    expect(json_response['userdetail']['user'].keys).to include('can_see_all_tickets_from_associated_departments')
    expect(json_response['userdetail']['user']['can_see_all_tickets_from_associated_departments']).to eq(@agent.department_head?)
  end

  it "should consume day pass for oa if day pass is not granted" do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(true)
    post :consume_daypass
    expect(json_response['success']).to eq(true)
  end

  it "should return day pass not available if grant day pass is returned false" do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
    allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
    post :consume_daypass
    expect(json_response['daypass_not_available']).to eq(true)
  end

  it "should not consume a day pass if its already consumed" do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
    post :consume_daypass
    expect(json_response['success']).to eq(true)
  end

  it "should return true if day pass is already consumed" do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(Time.zone.now.strftime("%Y-%m-%d %H:%M"))
    post :daypass
    expect(json_response['is_daypass_consumed']).to eq(true)
  end

  it "should return false if day pass is not consumed" do
    allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(nil)
    post :daypass
    expect(json_response['is_daypass_consumed']).to eq(false)
  end

end