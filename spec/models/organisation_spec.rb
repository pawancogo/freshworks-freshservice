# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Organisation, type: :model do
  describe '#enqueue_citadel_updates_for_domain_change' do
    let(:organisation) do
      Organisation.create!(
        name: 'Citadel domain org',
        org_uid: SecureRandom.hex(10),
        domain: 'old.example.com'
      )
    end

    before do
      OrgAccount.create!(org_id: organisation.id, account_id: @account.id)
    end

    it 'enqueues UpdateCitadel for each linked account with fw-otel-organisation-domain metadata' do
      allow(SidekiqWorker).to receive(:enqueue) # avoid call_original: enqueue deletes :account_id from params
      organisation.update!(domain: 'new.example.com')
      expect(SidekiqWorker).to have_received(:enqueue).with(
        UpdateCitadel,
        hash_including(
          account_id: @account.id,
          action: :update_account,
          metadata: { 'fw-otel-organisation-domain' => 'new.example.com' }
        )
      )
    end

    it 'returns early without enqueuing when domain is blank after update' do
      allow(SidekiqWorker).to receive(:enqueue)
      organisation.update!(domain: '')
      expect(SidekiqWorker).not_to have_received(:enqueue).with(UpdateCitadel, anything)
    end
  end
end
