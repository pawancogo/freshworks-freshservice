# frozen_string_literal: true

require 'rails_helper'

RSpec.shared_context 'extension sync setup' do
  let(:account) do
    instance_double('Account',
      id: 100,
      freshid_account_id: 100000000,
      name: 'LightHouse',
      subscription: subscription,
      full_domain: 'lighthouse.freshservice.com',
      organisation_domain: 'lighthouse.freshworks.com',
      helpdesk_name: 'SupportDesk',
      time_zone: 'Alaska'
    )
  end

  let(:subscription) do
    instance_double('Subscription',
      subscription_plan_id: 14,
      state: 'trial'
    )
  end

  let(:portal) do
    instance_double('Portal', language: 'en', account: account)
  end

  let(:system_user) do
    instance_double('User',
      id: 1,
      freshid_uuid: '1234567890',
      helpdesk_agent: false,
      account: account,
      previous_changes: {},
      deleted: false,
      user_role: 1
    )
  end

  let(:agent_user) { instance_double('User', id: 2, freshid_uuid: '1111111111', account: account, user_role: 0) }
  let(:agent) { instance_double('Agent', user: agent_user, occasional: false, license_type: :it_agent, account: account) }
  let(:occasional_agent) { instance_double('Agent', user: agent_user, occasional: true, license_type: :it_agent, account: account) }

  let(:requester) do
    instance_double('User',
      id: 3,
      freshid_uuid: '2222222222',
      helpdesk_agent: false,
      account: account,
      previous_changes: {},
      deleted: false,
      user_role: 0,
      jit_user: false
    )
  end
end
