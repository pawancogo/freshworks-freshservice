# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::Reset do
  include PortalVersionsHelpers
  describe '#call' do

    context 'when user reset the portal to Last published version' do
      it 'returns true' do
        @agent.make_current
        create_draft_with_dummy_params(@agent)
        expect(Portal::Version::Reset.new(portal: @account.main_portal, params: {to: 'last_published'}).call).to eq(true)
        discard_draft(@agent)
      end
    end

    context 'when user reset the portal to default version' do
      it 'returns true' do
        @agent.make_current
        expect(Portal::Version::Reset.new(portal: @account.main_portal, params: {to: 'default'}).call).to eq(true)
      end
    end

    context 'when user reset the portal to try_it_out initial version' do
      context 'when user is in try_it_out mode' do
        it 'returns true' do
          stub_try_it_out_rspec
          @agent.make_current
          expect(Portal::Version::Reset.new(portal: @account.main_portal, params: {to: 'try_it_out_initial_version'}).call).to eq(true)
        end
      end

      context 'when user is not in try_it_out mode' do
        it 'returns nil' do
          allow_any_instance_of(Portal).to receive(:try_it_out?).and_return(false)
          @agent.make_current
          expect(Portal::Version::Reset.new(portal: @account.main_portal, params: {to: 'try_it_out_initial_version'}).call).to eq(nil)
        end
      end
    end

    context 'when user reset the portal to dummy version' do
      it 'returns false' do
        expect(Portal::Version::Reset.new(portal: @account.main_portal, params: {to: 'dummy'}).call).to eq(false)
      end
    end
  end
end
