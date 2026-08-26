# frozen_string_literal: true
require 'rails_helper'

RSpec.describe MspI18nUtil do
  describe '.i18n' do
    let(:msp_enabled_account) { double('Account', msp_enabled?: true) }
    let(:msp_disabled_account) { double('Account', msp_enabled?: false) }

    before do
      allow(Account).to receive(:current).and_return(current_account)
    end

    context 'when MSP is enabled' do
      let(:current_account) { msp_enabled_account }

      it 'translates key using MSP_I18N_KEY_MAP if key is mapped' do
        expect(I18n).to receive(:t).with('module_names.contacts', anything).and_return('Translated Value')
        result = described_class.i18n('module_names.requesters', anything)
        expect(result).to eq('Translated Value')
      end

      it 'does not alter the key if it is not mapped' do
        expect(I18n).to receive(:t).with('some.other.key', anything).and_return('Other Value')
        result = described_class.i18n('some.other.key', anything)
        expect(result).to eq('Other Value')
      end
    end

    context 'when MSP is disabled' do
      let(:current_account) { msp_disabled_account }

      it 'does not alter the key even if it is in MSP_I18N_KEY_MAP' do
        expect(I18n).to receive(:t).with('module_names.requesters', anything).and_return('Original Value')
        result = described_class.i18n('module_names.requesters', anything)
        expect(result).to eq('Original Value')
      end
    end

    context 'when Account.current is nil' do
      let(:current_account) { nil }

      it 'does not alter the key even if it is in MSP_I18N_KEY_MAP' do
        expect(I18n).to receive(:t).with('module_names.requesters', anything).and_return('Original Value')
        result = described_class.i18n('module_names.requesters', anything)
        expect(result).to eq('Original Value')
      end
    end
  end
end
