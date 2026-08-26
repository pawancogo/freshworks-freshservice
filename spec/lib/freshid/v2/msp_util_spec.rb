# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Freshid::V2::MspUtil do
  let(:dummy_class) { Class.new { include Freshid::V2::MspUtil } }
  let(:instance) { dummy_class.new }
  let(:account) { @account }
  let(:portal) { @account.main_portal }
  let(:params) do
    {
      event_type: 'ENTRYPOINT_UPDATED',
      entrypoint: {
        entrypoint_id: '123',
        title: 'Test Entrypoint',
        entrypoint_url: 'https://example.com',
        accounts: [{ id: account.id, product_id: FRESHID_V2_PRODUCT_ID }],
        portals: [{ id: portal.id, account_id: account.id, name: portal.name, url: account.full_domain }]
      }
    }
  end

  before do
    allow(instance).to receive(:fetch_fsaccount).and_yield(account)
    allow(account).to receive(:main_portal_from_cache).and_return(portal)
    allow(portal).to receive(:clear_entrypoint_details)
    allow(portal).to receive(:update_entrypoint_details)
    allow(portal).to receive(:update_sso_configured_details)
    allow(portal).to receive(:id).and_return(portal.id)
    allow_any_instance_of(Portal).to receive(:entrypoint_id).and_return('123')
    allow(account).to receive(:freshid_account_id).and_return(account.id)
    allow(account).to receive(:get_freshid_v2_account_id).and_return(account.id)
    allow(account).to receive(:freshid_v2_sso_migration_details).and_return({ freshid_account_id: account.id })
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
  end

  describe '#update_portal_preferences' do
    context 'when main_portal is true for non msp' do
      it 'updates the main portal preferences' do
        portal_ids = instance.update_portal_preferences(true, params, account.id, params[:entrypoint][:portals].first, [account.id])
        expect(portal_ids).to include(portal.id)
      end
    end

    context 'when main_portal is false for msp' do
      it 'updates the main portal preferences' do
        portal_ids = instance.update_portal_preferences(false, params, account.id, params[:entrypoint][:portals].first, [account.id])
        expect(portal_ids).to include(portal.id)
      end
    end

    context 'when an exception occurs' do
      it 'logs the error and notifies NewRelic' do
        allow(instance).to receive(:fetch_fsaccount).and_raise(StandardError, 'Test error')
        expect(Rails.logger).to receive(:error).with(/Updating portal preferences failed/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError), description: 'Error while updating entrypoint details in portals')
        instance.update_portal_preferences(true, params, account.id, params[:entrypoint][:accounts].first, [account.id])
      end
    end
  end

  describe '#find_portal (line 121 and branches)' do
    it 'returns main_portal_from_cache when its freshid_portal_id equals portal_id' do
      allow(account).to receive(:main_portal_from_cache).and_return(portal)
      allow(portal).to receive(:freshid_portal_id).and_return('fid-123')
      result = instance.find_portal(account, 'fid-123', portal.name, 'example.com')
      expect(result).to eq(portal)
    end

    it 'returns account.portals.find_by when main_portal freshid_portal_id does not match portal_id' do
      other_portal = double('Portal')
      allow(account).to receive(:main_portal_from_cache).and_return(portal)
      allow(portal).to receive(:freshid_portal_id).and_return('other-id')
      allow(account).to receive(:portals).and_return(double('portals', find_by: other_portal))
      result = instance.find_portal(account, 'fid-123', 'SubPortal', 'sub.example.com')
      expect(result).to eq(other_portal)
      expect(account.portals).to have_received(:find_by).with(portal_url: 'sub.example.com', name: 'SubPortal')
    end
  end
end
