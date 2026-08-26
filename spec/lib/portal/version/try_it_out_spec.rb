# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::TryItOut do
  include PortalVersionsHelpers
  describe '#call' do

    context 'when portal_designer feature is not enabled for the account' do
      it 'returns true' do
        # stub
        allow_any_instance_of(Portal).to receive(:allow_portal_designer?).and_return(false)
        allow_any_instance_of(Portal).to receive(:try_it_out!).and_return(true)
        # stub

        @agent.make_current
        expect(Portal::Version::TryItOut.new(portal: @account.main_portal).call).to eq(true)
      end
    end

    context 'when portal_designer feature is already enabled for the account' do
      it 'returns nil' do
        stub_portal_designer_feature_rspec
        expect(Portal::Version::TryItOut.new(portal: @account.main_portal).call).to eq(nil)
      end
    end

    context 'when user is already in try it out mode' do
      it 'returns nil' do
        stub_try_it_out_rspec
        expect(Portal::Version::TryItOut.new(portal: @account.main_portal).call).to eq(nil)
      end
    end
  end
end
