# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::Analytics do

  describe '#ai_platform_analytics_token' do
    context "when user is requester" do
      it "returns nil" do
        requester = create_dummy_customer
        requester.make_current
        expect(Freddy::Analytics.ai_platform_analytics_token).to eq(nil)
      end
    end

    context "when user is nil" do
      it "returns nil" do
        User.reset_current
        expect(Freddy::Analytics.ai_platform_analytics_token).to eq(nil)
      end
    end

    context 'when error is raised' do
      it 'rescue nil' do
        @agent.make_current
        allow_any_instance_of(Freddy::Analytics).to receive(:user_authorization_token).and_raise(StandardError)
        expect(Freddy::Analytics.ai_platform_analytics_token).to eq(nil)
      end
    end

    context 'when user is agent' do
      it 'returns token' do
        @agent.make_current
        allow_any_instance_of(Freddy::Analytics).to receive(:user_authorization_token).and_return('dummy_token')
        expect(Freddy::Analytics.ai_platform_analytics_token).to eq('dummy_token')
      end
    end
  end
end
