# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::Account::Portal do
  include_context 'extension sync setup'

  let(:context) { { account: { organisation_domain: account.organisation_domain } } }
  let(:subject) { described_class.new(context) }

  describe '#meta' do
    it 'returns the correct meta information' do
      allow(account).to receive(:previous_changes).and_return({})
      expected_meta = {
        account: {
          full_domain: account.full_domain,
          organisation_domain: account.organisation_domain
        }
      }
      expect(subject.meta(portal)).to eq(expected_meta)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      expected_payload = {
        domain: portal.account.full_domain,
        locale: ::User::FRESHID_LANGUAGE_MAPPING_INVERT[portal.language].to_s
      }
      expect(subject.payload(portal)).to eq(expected_payload)
    end
  end

  describe '.sync?' do
    it 'returns false if entity is not the main portal' do
      allow(portal).to receive(:main_portal).and_return(false)
      expect(subject.sync?(portal)).to be_falsey
    end

    it 'returns true if action is create' do
      allow(portal).to receive(:main_portal).and_return(true)
      expect(subject.sync?(portal, :create)).to be_truthy
    end

    it 'returns true if there are changes in CHANGE_SET_LIST' do
      allow(portal).to receive(:main_portal).and_return(true)
      allow(portal).to receive(:previous_changes).and_return({ 'language' => %w[en fr] })
      expect(subject.sync?(portal)).to be_truthy
    end

    it 'returns false if there are no changes in CHANGE_SET_LIST' do
      allow(portal).to receive(:main_portal).and_return(true)
      allow(portal).to receive(:previous_changes).and_return({})
      expect(subject.sync?(portal)).to be_falsey
    end
  end

  describe '#enqueue_freshid_update' do
    it 'calls the parent method with async set to false' do
      expect_any_instance_of(Freshid::V2::Extensions::Account::Account).to receive(:enqueue_freshid_update).with(portal, :update)
      subject.enqueue_freshid_update(portal, :update)
    end
  end
end
