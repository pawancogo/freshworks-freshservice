# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::Migration do
  describe '#call' do

    context 'when user migrate v1 account' do
      it 'returns true' do
        @account.disable_support_v2
        @agent.make_current
        allow_any_instance_of(Portal::Version).to receive(:draft!).and_return(true)
        expect(Portal::Version::Migration.new(portal: @account.main_portal).call).to eq(true)
      end
    end

    context 'when user migrate v2 account' do
      it 'returns true' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        @agent.make_current
        allow_any_instance_of(Portal::Version).to receive(:draft!).and_return(true)
        expect(Portal::Version::Migration.new(portal: @account.main_portal).call).to eq(true)
      end
    end
  end
end
