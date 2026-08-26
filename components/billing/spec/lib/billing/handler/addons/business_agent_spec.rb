# frozen_string_literal: true

require_relative '../../../../spec_helper'

include UsersHelper

RSpec.describe Billing::Handler::Addons::BusinessAgent do

  it 'should convert Business agents to IT occasional agents when business_agent_count > 0 and downgraded to non business agent plan' do
    business_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent'])
    described_class.call(addon: nil, subscription: @account.subscription, options: {operation: :removal})
    business_agent.agent.license_type.should eql 'it_agent'
    business_agent.occasional_agent?.should eql true
  end

  it 'raise exception when full time business agents have exception' do
    allow(Account.current).to receive(:full_time_business_agents).and_raise(StandardError)
    expect(Rails.logger).to receive(:tagged).with('BUSINESS-AGENT-ADDON-HANDLER-1')
    described_class.call(addon: nil, subscription: @account.subscription, options: {operation: :removal})
  ensure
    @account.make_current
  end
end
