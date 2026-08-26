# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AccountBlueprint, type: :blueprint do
  before_all do
    @account.make_current
  end

  before do
    main_portal = double(portal_url: 'https://example.freshservice.com', language: 'en')
    allow(@account).to receive(:main_portal_from_cache).and_return(main_portal)
    allow(@account).to receive(:fr_app).and_return(nil)
  end

  describe 'skeleton view' do
    # Classification: High | Type: Happy Path | Scenario: When @account.itam_powered_from_device42? is true,
    # described_class.render_as_hash(@account, view: :skeleton) should return sku_names as ['D42'].
    # Impact: Consumers (e.g., FreshVisuals, central sync) rely on sku_names to correctly identify Device42 vs
    # Default ITAM providers; incorrect values from itam_powered_from_device42? would break integrations and reporting.
    it 'renders sku_names as ["D42"] when itam_powered_from_device42? is true' do
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
      data = described_class.render_as_hash(@account, view: :skeleton)
      expect(data[:sku_names]).to eq(['D42'])
    end

    it 'renders sku_names as ["Default"] when itam_powered_from_device42? is false' do
      allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
      data = described_class.render_as_hash(@account, view: :skeleton)
      expect(data[:sku_names]).to eq(['Default'])
    end

    it 'renders freshid_account_id from the account' do
      allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
      data = described_class.render_as_hash(@account, view: :skeleton)
      expect(data[:freshid_account_id]).to eq(@account.freshid_account_id)
    end
  end
end
