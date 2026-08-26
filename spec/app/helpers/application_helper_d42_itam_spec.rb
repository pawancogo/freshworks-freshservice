# frozen_string_literal: false
require 'spec_helper'

RSpec.describe ApplicationHelper, type: :helper do
  let(:account) { @account.make_current }
  include UsersHelper
  include RolesHelper

  before(:each) do
    @account.make_current
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#add_d42_itam_buttons' do
    it 'Should add d42 buttons when manage_ci privilege is available' do
      headers = []
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(@account).to receive(:features_included?).with(:software_asset_management).and_return(true)
      expect(helper).to receive(:any_workspace_privilege?).with(:manage_ci).exactly(ApplicationHelper::D42_ITAM_BUTTONS.length).times.and_return(true)

      helper.send(:add_d42_itam_buttons, headers)

      expect(headers).not_to be_empty
    end

    it 'Should not add d42 buttons when manage_ci privilege is unavailable' do
      headers = []
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(@account).to receive(:features_included?).with(:software_asset_management).and_return(true)
      expect(helper).to receive(:any_workspace_privilege?).with(:manage_ci).exactly(ApplicationHelper::D42_ITAM_BUTTONS.length).times.and_return(false)

      helper.send(:add_d42_itam_buttons, headers)

      expect(headers).to be_empty
    end

    it 'Should not add d42 buttons when ham and sam features are unavailable' do
      headers = []
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:features_included?).with(:hardware_asset_management).and_return(false)
      allow(@account).to receive(:features_included?).with(:software_asset_management).and_return(false)

      helper.send(:add_d42_itam_buttons, headers)

      expect(headers).to be_empty
    end
  end
end
