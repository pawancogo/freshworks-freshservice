# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::TemplatesHelper, type: :helper do
  include Admin::TemplatesHelper

  describe 'Api V1 Deprecation' do
    context 'test api_v1_allowed_account?' do
      it 'return true if account is api v1 deprecation enable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        expect(api_v1_allowed_account?).to be_truthy
      end

      it 'return false if account is api v1 deprecation disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        expect(api_v1_allowed_account?).to be_falsey
      end

      it 'return false if api v1 deprecation erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        expect(api_v1_allowed_account?).to be_falsey
      end
    end

    context 'Checking back texts in MSP mode for rebranding' do
      it 'When mee_multiple_portals_erm flag is enabled for ESM' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        expect(portals_back_text).to eql(I18n.t('admin.home.index.multi-portals'))
      end
      it 'When mee_multiple_portals_erm flag is enabled for Non ESM' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        expect(portals_back_text).to eql(I18n.t('admin.home.index.portal'))
      end
      it 'When mee_multiple_portals_erm flag is disabled' do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
        expect(portals_back_text).to eql(I18n.t('admin.home.index.rebranding'))
      end
    end

    context 'test api_v1_deprecated_account?' do
      it 'return true if account is deprecate_api_v1 enable and restricted' do
        allow_any_instance_of(Account).to receive(:deprecate_api_v1?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        expect(api_v1_deprecated_account?).to be_truthy
      end

      it 'return false if account is deprecate_api_v1 enable and not restricted' do
        allow_any_instance_of(Account).to receive(:deprecate_api_v1?).and_return(true)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        expect(api_v1_deprecated_account?).to be_falsey
      end

      it 'return false if account is deprecate_api_v1 disable and restricted' do
        allow_any_instance_of(Account).to receive(:deprecate_api_v1?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
        expect(api_v1_deprecated_account?).to be_falsey
      end

      it 'return false if account is deprecate_api_v1 disable and not restricted' do
        allow_any_instance_of(Account).to receive(:deprecate_api_v1?).and_return(false)
        allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
        expect(api_v1_deprecated_account?).to be_falsey
      end
    end
  end
end
