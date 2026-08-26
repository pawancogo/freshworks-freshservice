# frozen_string_literal: true

require_relative '../../spec_helper'

module WorkflowService
  RSpec.describe RegisterAccountService do
    describe '#perform' do
      PRODUCT_NAME = 'freshservice'.freeze

      let(:subscription) { double('subscription', state: 'trial') }
      let(:workspace1) { double('workspace', name: 'IT', display_id: 2, primary: true, restricted: false, state: 1, template_type: 1, preferences: {}, updated_by: 1) }
      let(:workspace2) { double('workspace', name: 'Global', display_id: 1, primary: false, restricted: false, state: 1, template_type: 0, preferences: {}, updated_by: nil) }
      let(:account) do
        double('account',
          name: 'Test Account',
          full_domain: 'localhost.freshgenie.com',
          id: 1,
          subscription_from_cache: subscription,
          plan_name: :enterprise,
          time_zone: 'Chennai',
          workspaces: [workspace1, workspace2],
          im_sandbox?: false
        )
      end

      before do
        allow(Account).to receive(:current).and_return(account)
        stub_const('WAAS_MGMT_CONFIG', { 'endpoint' => 'http://localhost:8065' })
      end

      it 'calls Proxy.new with the correct arguments' do
        proxy = double('Proxy', call: nil)

        expect(Proxy).to receive(:new).with(
          url: 'http://localhost:8065/api/channel/automator/accounts',
          request_method: :post,
          body: {
            account: {
              name: 'Test Account',
              full_domain: 'localhost.freshgenie.com',
              id: 1,
              state: 'trial',
              plan_name: :enterprise,
              time_zone: 'Chennai',
              product_name: PRODUCT_NAME,
              sandbox_account: false
            },
            workspaces: [
              {
                name: 'IT',
                id: 2,
                primary: true,
                restricted: false,
                state: 1,
                template_type: 1,
                preferences: {},
                updated_by: 1
              },
              {
                name: 'Global',
                id: 1,
                primary: false,
                restricted: false,
                state: 1,
                template_type: 0,
                preferences: {},
                updated_by: nil
              }
            ]
          }
        ).and_return(proxy)
        expect(proxy).to receive(:call)
        described_class.new.perform({})
      end
    end
  end
end
