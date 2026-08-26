# frozen_string_literal: true
require 'spec_helper'

describe Portal::Constants, type: :unit do
  describe 'MAPPED_WORKSPACES constants' do
    it 'defines MAPPED_WORKSPACES_ALL constant' do
      expect(Portal::Constants::MAPPED_WORKSPACES_ALL).to eq('all')
    end

    it 'defines MAPPED_WORKSPACES_SPECIFIC constant' do
      expect(Portal::Constants::MAPPED_WORKSPACES_SPECIFIC).to eq('specific')
    end

    it 'has frozen constants' do
      expect(Portal::Constants::MAPPED_WORKSPACES_ALL).to be_frozen
      expect(Portal::Constants::MAPPED_WORKSPACES_SPECIFIC).to be_frozen
    end

    it 'defines trial portal cap' do
      expect(Portal::Constants::TRIAL_ACCOUNT_MAX_PORTALS).to eq(3)
    end
  end
end
