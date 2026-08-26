# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentAvailabilityUtil do
  include AgentAvailabilityUtil

  before { @agent.make_current }
  before_all do
    @account.features.round_robin.create
    @agent.make_current
  end

  it 'should check if round_robin_feature is enabled for a user' do
    response = round_robin_feature_enabled?
    expect(response).to be true
  end
end
