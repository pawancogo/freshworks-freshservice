# frozen_string_literal: true

require 'spec_helper'

describe Admin::WidgetConfigController do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it 'updates the widget setting as true' do
    put :settings, params: { feedback_widget_enabled: true }, format: :json
    @account.reload
    expect(response.status).to eq(200)
    @account.account_additional_settings.additional_settings[:feedback_widget_enabled].should be_eql(true)
  end

  it 'updates the widget setting as false' do
    put :settings, params: { feedback_widget_enabled: false }, format: :json
    @account.reload
    expect(response.status).to eq(200)
    @account.account_additional_settings.additional_settings[:feedback_widget_enabled].should be_eql(false)
  end

  it 'throws unprocessable_entity when update widget settings failed' do
    allow_any_instance_of(Admin::WidgetConfigController).to receive(:update_widget_settings).and_return(false)
    put :settings, params: { feedback_widget_enabled: true }, format: :json
    expect(response.status).to eq(422)
  end
end
