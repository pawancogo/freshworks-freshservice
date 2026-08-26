# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::Account::AccountAdditionalSetting do
  include_context 'extension sync setup'

  let(:context) { { account: { organisation_domain: account.organisation_domain } } }
  let(:subject) { described_class.new(context) }
  let(:account_additional_setting) { instance_double('AccountAdditionalSetting', account: account, additional_settings: {}) }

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
    before do
      allow(account_additional_setting).to receive(:date_format).and_return('dd/mm/yyyy')
      allow(account_additional_setting).to receive(:try).with(:[], :time_format).and_return('12h')
      allow(account).to receive(:itam_powered_from_device42?).and_return(false)
    end

    it 'returns the correct payload' do
      expected_payload = {
        domain: account.full_domain,
        account_extensions: {
          date_format: 'dd/mm/yyyy',
          time_format: '12h',
          itam_version: AccountConstants::FRESHSERVICE_ITAM_VERSION
        }
      }
      expect(subject.payload(account_additional_setting)).to eq(expected_payload)
    end

    it 'uses default time format when time_format is nil' do
      allow(account_additional_setting).to receive(:try).with(:[], :time_format).and_return(nil)

      payload = subject.payload(account_additional_setting)
      expect(payload[:account_extensions][:time_format]).to eq(FsTimeFormat::TIME_FORMATS[:default])
      expect(payload[:account_extensions][:itam_version]).to eq(AccountConstants::FRESHSERVICE_ITAM_VERSION)
    end

    it 'returns Device42 ITAM version when itam_powered_from_device42 is true' do
      allow(account).to receive(:itam_powered_from_device42?).and_return(true)

      payload = subject.payload(account_additional_setting)
      expect(payload[:account_extensions][:itam_version]).to eq(AccountConstants::DEVICE42_ITAM_VERSION)
    end
  end

  describe '#sync?' do
    it 'returns true if action is create' do
      expect(subject.sync?(account_additional_setting, :create)).to be_truthy
    end

    it 'returns true if date_format has changed' do
      allow(account_additional_setting).to receive(:previous_changes).and_return({ date_format: %w[old new] })
      expect(subject.sync?(account_additional_setting)).to be_truthy
    end

    it 'returns false if additional_settings does not exist in previous_changes' do
      allow(account_additional_setting).to receive(:previous_changes).and_return({ other_field: %w[old new] })
      expect(subject.sync?(account_additional_setting)).to be_falsey
    end

    it 'returns true if time_format has changed in additional_settings' do
      allow(account_additional_setting).to receive(:previous_changes).and_return(
        { additional_settings: [{ time_format: '12h' }, { time_format: '24h' }] }
      )
      expect(subject.sync?(account_additional_setting)).to be_truthy
    end

    it 'returns false if time_format has not changed in additional_settings' do
      allow(account_additional_setting).to receive(:previous_changes).and_return(
        { additional_settings: [{ time_format: '12h' }, { time_format: '12h' }] }
      )
      expect(subject.sync?(account_additional_setting)).to be_falsey
    end

    it 'returns true if time_format changed in additional_settings from nil to 12h' do
      allow(account_additional_setting).to receive(:previous_changes).and_return(
        { additional_settings: [nil, { time_format: '12h' }] }
      )
      expect(subject.sync?(account_additional_setting)).to be_truthy
    end

    context 'flags changes' do
      it 'returns true if itam_powered_from_device42 flag was added' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [{}, { 'itam_powered_from_device42' => true }] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => true })
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end

      it 'returns true if itam_powered_from_device42 flag was removed' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [{ 'itam_powered_from_device42' => true }, {}] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({})
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end

      it 'returns true if itam_powered_from_device42 flag value changed' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [{ 'itam_powered_from_device42' => true }, { 'itam_powered_from_device42' => false }] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => false })
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end

      it 'returns false if itam_powered_from_device42 flag unchanged but other flags changed' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [{ 'itam_powered_from_device42' => true, 'other_flag' => false }, { 'itam_powered_from_device42' => true, 'other_flag' => true }] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => true, 'other_flag' => true })
        expect(subject.sync?(account_additional_setting)).to be_falsey
      end

      it 'returns false if flags changed but itam_powered_from_device42 was not involved' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [{ 'other_flag' => false }, { 'other_flag' => true }] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'other_flag' => true })
        expect(subject.sync?(account_additional_setting)).to be_falsey
      end

      it 'handles nil in flags array first element gracefully' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [nil, { 'itam_powered_from_device42' => true }] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => true })
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end

      it 'uses empty hash fallback when previous_changes flags array is empty' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: [] }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => true })
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end

      it 'handles safely when previous_changes flags value is nil' do
        allow(account_additional_setting).to receive(:previous_changes).and_return(
          { flags: nil }
        )
        allow(account_additional_setting).to receive(:flags).and_return({ 'itam_powered_from_device42' => true })
        expect(subject.sync?(account_additional_setting)).to be_truthy
      end
    end
  end
end
