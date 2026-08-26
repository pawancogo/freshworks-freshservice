# frozen_string_literal: true
require 'spec_helper'
module Channel
  RSpec.describe ChannelAuditLogsController, type: :controller, v2_controller: true do
    include AuditLogsTestHelper
    before { setup }
    it 'webhook', :sidekiq_testing_disable do
      token = JWT.encode({ account_id: @account.id, current_user_id: @agent.id, exp: 1.hour.from_now.to_i }, Helpdesk::SECRET_2)

      expect(SidekiqWorker).to receive(:enqueue).with(ExportAudit, anything).once
      post(:webhook, params: controller_params({token: token})[:params])
      assert_response(200)
    end

    it "webhook tampered token" do
      token = "#{JWT.encode({ account_id: @account.id, current_user_id: @agent.id, exp: 1.hour.from_now.to_i }, Helpdesk::SECRET_2)}_1"
      post(:webhook, controller_params.merge!(token: token))
      assert_response(400)
    end
    it "webhook expired token" do
      token = JWT.encode({ account_id: @account.id, current_user_id: @agent.id, exp: 1.hour.ago.to_i }, Helpdesk::SECRET_2)
      post(:webhook, controller_params.merge!(token: token))
      assert_response(400)
    end

    describe '#force_jwt_auth_except_actions' do
      it 'returns webhook as the excepted action' do
        expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%w[webhook])
      end
    end

  end
end
