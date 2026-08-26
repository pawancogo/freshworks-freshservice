# frozen_string_literal: true
require 'rails_helper'

RSpec.describe AccountSignup::SignupHelper, type: :helper do
  include WorkspaceHelper

  describe '#empty_states_filter' do

    before do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
    end

    context 'when single workspace mode is enabled and current workspace is default' do
      it 'returns Workspace::WORKSPACE_FIXTURES minus Workspace::EMPTY_STATES_FIXTURES' do
        primary_ws = create_workspaces({ primary: true, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }).make_current
        allow(Workspace).to receive(:current).and_return(primary_ws)
        allow_any_instance_of(Workspace).to receive(:default_workspace?).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        expect(helper.send(:empty_states_filter)).to eq(Workspace::WORKSPACE_FIXTURES - Workspace::EMPTY_STATES_FIXTURES)
      end
    end

    context 'when single workspace mode is not enabled' do
      it 'returns Workspace::WORKSPACE_FIXTURES' do
        allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        expect(helper.send(:empty_states_filter)).to eq(Workspace::WORKSPACE_FIXTURES)
      end
    end

    context 'when single workspace mode is enabled but current workspace is not default' do
      it 'returns Workspace::WORKSPACE_FIXTURES' do
        allow_any_instance_of(Account).to receive(:na_region_signup?).and_return(true)
        secondary_ws = create_workspaces({ primary: false }).make_current
        allow(Workspace).to receive(:current).and_return(secondary_ws)
        allow(Workspace).to receive(:default_workspace?).and_return(false)
        expect(helper.send(:empty_states_filter)).to eq(Workspace::WORKSPACE_FIXTURES)
      end
    end
  end

  describe '.country_exists_in_region?' do
    let(:region) { 'SUPPORTED_REGIONS' }
    let(:country) { 'US' }

    context 'when the region exists' do
      it 'returns true if the country exists in the region' do
        expect(helper.send(:country_exists_in_region?, country, region)).to eq(true)
      end

      it 'returns false if the country does not exist in the region' do
        expect(helper.send(:country_exists_in_region?, 'Spain', region)).to eq(false)
      end
    end

    context 'when the region does not exist' do
      it 'returns false' do
        expect(helper.send(:country_exists_in_region?, country, '')).to eq(false)
      end
    end
  end

  describe '#na_signup?' do
    context 'when country exists in SUPPORTED_REGIONS' do
      it 'returns true' do
        allow(helper).to receive(:country).and_return('US')
        allow(helper).to receive(:country_exists_in_region?).with('US', 'SUPPORTED_REGIONS').and_return(true)
        expect(helper.send(:na_signup?)).to eq(true)
      end
    end

    context 'when country does not exist in SUPPORTED_REGIONS' do
      it 'returns false' do
        allow(helper).to receive(:country).and_return('Spain')
        allow(helper).to receive(:country_exists_in_region?).with('Spain', 'SUPPORTED_REGIONS').and_return(false)
        expect(helper.send(:na_signup?)).to eq(false)
      end
    end
  end
end
