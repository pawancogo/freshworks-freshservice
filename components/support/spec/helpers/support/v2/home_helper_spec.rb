# frozen_string_literal: true

require Rails.root.join('spec/spec_helper.rb')

RSpec.describe Support::V2::HomeHelper, type: :helper do
  include described_class

  before_all do
    @account.make_current
    @user = create_dummy_customer
  end

  describe '#logged_in_features' do
    let(:portal_info_double) { double('Support::PortalWrapper') }
    let(:portal_double) { instance_double(Portal) }

    before do
      allow(self).to receive(:portal_info).and_return(portal_info_double)
      allow(portal_info_double).to receive(:includes_feature?).and_return(false)
      allow(self).to receive(:current_user).and_return(@user)
      allow(self).to receive(:current_account).and_return(Account.current)
      allow(portal_double).to receive(:va_enabled?).and_return(false)
      allow(self).to receive(:current_portal).and_return(portal_double)
      allow(@user).to receive(:requester_with_pm_access?).and_return(false)
      allow(Account.current).to receive(:ham_enabled?).and_return(false)
      allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      allow(Account.current).to receive(:service_request_description?).and_return(false)
      allow(Account.current).to receive(:parallel_approvals?).and_return(false)
      allow(Account.current).to receive(:msp_enabled?).and_return(false)
      allow(Account.current).to receive(:ticket_archival?).and_return(false)
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
      allow(self).to receive(:dew_freddy_icon_enabled?).and_return(false)
      allow(@user).to receive(:active?).and_return(true)
    end

    context 'when major_incident feature is enabled' do
      before do
        allow(portal_info_double).to receive(:includes_feature?).with(:major_incident).and_return(true)
      end

      it 'sets post_incident_reports_enabled to true' do
        expect(logged_in_features[:post_incident_reports_enabled]).to be(true)
      end
    end

    context 'when major_incident feature is disabled' do
      before do
        allow(portal_info_double).to receive(:includes_feature?).with(:major_incident).and_return(false)
      end

      it 'sets post_incident_reports_enabled to false' do
        expect(logged_in_features[:post_incident_reports_enabled]).to be(false)
      end
    end
  end
end
