# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ConfigItem, type: :model do
  describe '.translated_key' do
    before do
      account = double('Account', msp_enabled?: false, features_included?: false)
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns assets translation when assets enabled (line 80)' do
      allow(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(true)
      expect(Cmdb::ConfigItem.translated_key(:assets)).to eq(I18n.t('lookup_fields.data_src.assets'))
    end

    it 'returns config_items translation when assets not enabled (line 80)' do
      allow(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(false)
      expect(Cmdb::ConfigItem.translated_key(:assets)).to eq(I18n.t('lookup_fields.data_src.config_items'))
    end

    it 'returns ci_type_assets translation when assets enabled (line 84)' do
      allow(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(true)
      expect(Cmdb::ConfigItem.translated_key(:ci_type)).to eq(I18n.t('lookup_fields.filter.ci_type_assets'))
    end

    it 'returns ci_type translation when assets not enabled (line 84)' do
      allow(Asset::CiTypeToAssetType).to receive(:is_assets_enabled?).and_return(false)
      expect(Cmdb::ConfigItem.translated_key(:ci_type)).to eq(I18n.t('lookup_fields.filter.ci_type'))
    end
  end
end
