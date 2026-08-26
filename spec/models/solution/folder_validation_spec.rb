# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::FolderValidation, type: :model do
  before do
    @account.make_current
  end

  def validation_stub(portal_access_mode)
    v = described_class.new({}, nil, true)
    v.portal_access_mode = portal_access_mode
    v
  end

  describe '#validate_specific_mode_multiple_portals' do
    it 'no-ops when multiple_portals_itsm is disabled' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      v = validation_stub('specific')
      v.send(:validate_specific_mode_multiple_portals)
      expect(v.errors[:portal_access_mode]).to be_empty
    end

    it 'no-ops when portal access mode is not specific' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      v = validation_stub('all')
      v.send(:validate_specific_mode_multiple_portals)
      expect(v.errors[:portal_access_mode]).to be_empty
    end

    it 'no-ops when account has more than one portal' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(@account).to receive(:total_portals).and_return(2)
      v = validation_stub('specific')
      v.send(:validate_specific_mode_multiple_portals)
      expect(v.errors[:portal_access_mode]).to be_empty
    end

    it 'adds error when only one portal exists and mode is specific' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(@account).to receive(:total_portals).and_return(1)
      v = validation_stub('specific')
      v.send(:validate_specific_mode_multiple_portals)
      expect(v.errors[:portal_access_mode]).to be_present
    end
  end
end
