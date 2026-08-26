# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::StorageUtils, type: :helper do
  include DocumentGeneratorHelper
  include described_class  # Include the module directly

  let(:storage_provider_id) { MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'] }

  describe '#marketplace_installed_storage_apps' do
    context 'when storage apps are successfully fetched' do
      let(:storage_apps) do
        [
          { id: storage_provider_id, name: 'SharePoint', installed_app_id: 100, app_enabled: true },
          { id: 20001, name: 'Google Drive', installed_app_id: 200, app_enabled: true },
          { id: 30001, name: 'Dropbox', installed_app_id: nil, app_enabled: false }
        ]
      end

      before do
        allow(self).to receive(:get_storage_apps).and_return(storage_apps)
      end

      it 'returns only installed storage apps' do
        result = marketplace_installed_storage_apps
        expect(result.count).to eq(2)
        expect(result.map { |app| app[:id] }).to contain_exactly(storage_provider_id, 20001)
      end

      it 'filters out apps without installed_app_id' do
        result = marketplace_installed_storage_apps
        expect(result.none? { |app| app[:id] == 30001 }).to be true
      end
    end

    context 'when get_storage_apps returns an error hash' do
      before do
        allow(self).to receive(:get_storage_apps).and_return({ error: 'failed to fetch apps' })
      end

      it 'returns an empty array' do
        result = marketplace_installed_storage_apps
        expect(result).to eq([])
      end
    end

    context 'when get_storage_apps returns nil' do
      before do
        allow(self).to receive(:get_storage_apps).and_return(nil)
      end

      it 'returns an empty array' do
        result = marketplace_installed_storage_apps
        expect(result).to eq([])
      end
    end

    context 'when get_storage_apps returns an empty array' do
      before do
        allow(self).to receive(:get_storage_apps).and_return([])
      end

      it 'returns an empty array' do
        result = marketplace_installed_storage_apps
        expect(result).to eq([])
      end
    end
  end

  describe '#find_installed_storage_app' do
    let(:storage_apps) do
      [
        { id: storage_provider_id, name: 'SharePoint', installed_app_id: 100, app_enabled: true },
        { id: 20001, name: 'Google Drive', installed_app_id: 200, app_enabled: false }
      ]
    end

    before do
      allow(self).to receive(:get_storage_apps).and_return(storage_apps)
    end

    context 'when storage app exists' do
      it 'returns the storage app by id' do
        result = find_installed_storage_app(storage_provider_id)
        expect(result).to eq({ id: storage_provider_id, name: 'SharePoint', installed_app_id: 100, app_enabled: true })
      end
    end

    context 'when storage app does not exist' do
      it 'returns nil' do
        result = find_installed_storage_app(99999)
        expect(result).to be_nil
      end
    end

    context 'when app_id is nil' do
      it 'returns nil' do
        result = find_installed_storage_app(nil)
        expect(result).to be_nil
      end
    end

    context 'when marketplace_installed_storage_apps returns empty array' do
      before do
        allow(self).to receive(:get_storage_apps).and_return(nil)
      end

      it 'returns nil' do
        result = find_installed_storage_app(storage_provider_id)
        expect(result).to be_nil
      end
    end
  end

  describe '#storage_app_enabled?' do
    let(:storage_apps) do
      [
        { id: 10001, name: 'SharePoint', installed_app_id: 100, app_enabled: true },
        { id: 20001, name: 'Google Drive', installed_app_id: 200, app_enabled: false },
        { id: 30001, name: 'Dropbox', installed_app_id: 300, app_enabled: nil }
      ]
    end

    before do
      allow(self).to receive(:get_storage_apps).and_return(storage_apps)
    end

    context 'when app is enabled' do
      it 'returns true' do
        result = storage_app_enabled?(10001)
        expect(result).to be true
      end
    end

    context 'when app is disabled' do
      it 'returns false' do
        result = storage_app_enabled?(20001)
        expect(result).to be false
      end
    end

    context 'when app_enabled is nil' do
      it 'returns false' do
        result = storage_app_enabled?(30001)
        expect(result).to be false
      end
    end

    context 'when app_id is blank' do
      it 'returns false for nil' do
        result = storage_app_enabled?(nil)
        expect(result).to be false
      end

      it 'returns false for empty string' do
        result = storage_app_enabled?('')
        expect(result).to be false
      end
    end

    context 'when app is not found' do
      it 'returns false' do
        result = storage_app_enabled?(99999)
        expect(result).to be false
      end
    end

    context 'when get_storage_apps returns error' do
      before do
        allow(self).to receive(:get_storage_apps).and_return({ error: 'failed to fetch apps' })
      end

      it 'returns false' do
        result = storage_app_enabled?(10001)
        expect(result).to be false
      end
    end
  end
end
