# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::FormFieldsController, type: :controller do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it 'should include TPCR fields' do
    %i(ticket problem change release).each do |mod|
      get :index, params: { module_name: mod }, format: :html
      assert_response(200)
      expect(response.body.include?("#{mod.to_s.titleize} Fields")).to(eq(true))
    end
  end

  it 'should redirect to field_templates - false case' do
    %i(time_entries).each do |mod|
      get :index, params: { module_name: mod }, format: :html
      assert_response(302)
    end
  end

  it 'MSP - should include ticket fields', account_mode: :msp do
    %i(ticket).each do |mod|
      get :index, params: { module_name: mod, workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :html
      assert_response(200)
      expect(response.body.include?("#{mod.to_s.titleize} Fields")).to(eq(true))
    end
  end

end
