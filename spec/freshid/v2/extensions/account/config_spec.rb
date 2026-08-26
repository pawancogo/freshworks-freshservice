# frozen_string_literal: true

require 'rails_helper'
require 'freshid/v2/extensions/setup'

RSpec.describe Freshid::V2::Extensions::Account::Config, type: :unit do
  include_context 'extension sync setup'

  let(:config_type) { ::Config::TYPES[:alert_management] }
  let(:global_workspace) { double('Workspace', display_id: 'global') }
  let(:account) { double('Account', full_domain: 'example.com', organisation_domain: 'example.org') }
  let(:entity) do
    double(
      'ConfigEntity',
      account: account,
      config_type: config_type,
      workspace_id: 'global',
      config: { url: 'ams.example.com' },
      previous_changes: {},
      destroyed?: false
    )
  end
  let(:subject) { described_class.new({}) }

  before do
    stub_const('Workspace', Class.new)
    allow(Workspace).to receive(:global_workspace).and_return(global_workspace)
    allow(global_workspace).to receive(:display_id).and_return('global')
  end

  describe '#meta' do
    it 'returns the correct meta information' do
      allow(account).to receive(:previous_changes).and_return({})
      expect(subject.meta(entity)).to eq(account: { full_domain: account.full_domain, organisation_domain: account.organisation_domain })
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      expected_payload = {
        domain: account.full_domain,
        account_extensions: {
          ams_full_domain: entity.config[:url]
        }
      }
      expect(subject.payload(entity)).to eq(expected_payload)
    end

    context 'when entity.config is nil' do
      it 'returns payload with nil ams_full_domain' do
        allow(entity).to receive(:config).and_return(nil)
        expected_payload = {
          domain: entity.account.full_domain,
          account_extensions: {
            ams_full_domain: nil
          }
        }
        expect(subject.payload(entity)).to eq(expected_payload)
      end
    end

    context 'when entity.config is empty hash' do
      it 'returns payload with nil ams_full_domain' do
        allow(entity).to receive(:config).and_return({ })
        expected_payload = {
          domain: entity.account.full_domain,
          account_extensions: {
            ams_full_domain: nil
          }
        }
        expect(subject.payload(entity)).to eq(expected_payload)
      end
    end

    context 'when entity.config is destroyed' do
      it 'returns payload with empty string ams_full_domain' do
        allow(entity).to receive(:destroyed?).and_return(true)
        expected_payload = {
          domain: entity.account.full_domain,
          account_extensions: {
            ams_full_domain: ''
          }
        }
        expect(subject.payload(entity)).to eq(expected_payload)
      end
    end

    context 'when entity.account is nil' do
      it 'raises an error' do
        allow(entity).to receive(:account).and_return(nil)
        expect { subject.payload(entity) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#sync?' do
    context 'when config_type is not alert_management' do
      it 'returns false' do
        allow(entity).to receive(:config_type).and_return(:other_type)
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when workspace_id is not global' do
      it 'returns false' do
        allow(entity).to receive(:workspace_id).and_return('other')
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when workspace_id is  nil' do
      it 'returns false' do
        allow(entity).to receive(:workspace_id).and_return(nil)
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when action is create' do
      it 'returns true' do
        expect(subject.sync?(entity, :create)).to be_truthy
      end
    end

    context 'when config url has changed' do
      it 'returns true if ams domain changed' do
        allow(entity).to receive(:previous_changes).and_return({ config: [{ url: 'old.example.com' }, { url: 'new.example.com' }] })
        expect(subject.sync?(entity)).to be_truthy
      end

      it 'returns false if ams domain did not change' do
        allow(entity).to receive(:previous_changes).and_return({ config: [{ url: 'same.example.com' }, { url: 'same.example.com' }] })
        expect(subject.sync?(entity)).to be_falsey
      end

      it 'returns false if previous_changes config is nil' do
        allow(entity).to receive(:previous_changes).and_return({ config: [nil, nil] })
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when global_workspace is nil' do
      it 'returns false' do
        allow(Workspace).to receive(:global_workspace).and_return(nil)
        expect(subject.sync?(entity)).to be_falsey
      end
    end
  end

  describe '#enqueue_freshid_update' do
    it 'calls the parent method with correct arguments' do
      expect_any_instance_of(Freshid::V2::Extensions::Account::Account).to receive(:enqueue_freshid_update).with(entity, :update)
      subject.enqueue_freshid_update(entity, :update)
    end

    context 'when config is nil' do
      it 'returns false' do
        allow(entity).to receive(:config).and_return(nil)
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when previous_changes does not include config' do
      it 'returns false' do
        allow(entity).to receive(:previous_changes).and_return({})
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when old_ams_domain and new_ams_domain are both nil' do
      it 'returns false' do
        allow(entity).to receive(:previous_changes).and_return({ config: [nil, nil] })
        expect(subject.sync?(entity)).to be_falsey
      end
    end

    context 'when old_ams_domain is nil and new_ams_domain is present' do
      it 'returns true' do
        allow(entity).to receive(:previous_changes).and_return({ config: [nil, { url: 'new.example.com' }] })
        expect(subject.sync?(entity)).to be_truthy
      end
    end
  end
end
