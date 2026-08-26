# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiAgentsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include UsersHelper
  include ClientHelper

  before { setup }

  def wrap_cname(params)
    { api_agent: params }
  end

  context 'Auto Translate Preference Update' do
    it 'should not allow updating when Freddy configs disallow translations (real freddy_translations_enabled? is false)' do
      test_agent = add_test_agent(@account).make_current
      login_as(test_agent)
      @account.make_current
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
      allow(FreddyConfigs).to receive(:translations?).and_return(false)
      expect(controller).to receive(:render_request_error).with(:bad_request, 400).and_call_original
      put :preferences, params: construct_params({ id: test_agent.id }, { auto_translate_disabled: true })[:params], format: :json
      assert_response 400
    end

    it 'should allow updating when addon and Freddy configs enable translations (real freddy_translations_enabled? is true)' do
      test_agent = add_test_agent(@account).make_current
      login_as(test_agent)
      @account.make_current
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
      allow(FreddyConfigs).to receive(:translations?).and_return(true)
      captured = nil
      allow(controller).to receive(:preferences_permitted_params).and_wrap_original do |m|
        captured = m.call
        captured
      end
      put :preferences, params: construct_params({ id: test_agent.id }, { auto_translate_disabled: true })[:params], format: :json
      assert_response 204
      expect(test_agent.reload.agent.preferences[:auto_translate_disabled]).to be_truthy
      expect(captured.to_unsafe_h.symbolize_keys).to eq(auto_translate_disabled: true)
    end
  end
end
