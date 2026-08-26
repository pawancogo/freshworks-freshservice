# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::SdSettingsBlueprint, type: :blueprint do
  describe 'basic view ticket_display_id' do
    it 'serializes get_ticket_display_id for sd_settings (not the accounts.ticket_display_id column alone)' do
      allow(@account).to receive(:get_ticket_display_id).and_return(99_001)

      json = described_class.render_as_json(@account, view: :sd_settings, root: :account)

      expect(json['account']['ticket_display_id']).to eq(99_001)
      expect(@account).to have_received(:get_ticket_display_id)
    end
  end

  describe 'sd_security_settings view restricted_helpdesk field (line 27)' do
    # Ternary: account.portal_config?(:restricted_helpdesk) ? 'create' : 'destroy'
    it "returns 'create' when portal_config? is true (then branch)" do
      allow(@account).to receive(:portal_config?).with(:restricted_helpdesk).and_return(true)

      json = described_class.render_as_json(@account, view: :sd_settings, root: :account)

      expect(json['account']['restricted_helpdesk']).to eq('create')
      expect(@account).to have_received(:portal_config?).with(:restricted_helpdesk)
    end

    it "returns 'destroy' when portal_config? is false (else branch)" do
      allow(@account).to receive(:portal_config?).with(:restricted_helpdesk).and_return(false)

      json = described_class.render_as_json(@account, view: :sd_settings, root: :account)

      expect(json['account']['restricted_helpdesk']).to eq('destroy')
      expect(@account).to have_received(:portal_config?).with(:restricted_helpdesk)
    end
  end
end
