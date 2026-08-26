# frozen_string_literal: true

require 'spec_helper'
RSpec.describe PortalCustomization::ContentDownloader do

  describe '#valid?' do
    context 'when portal_id is not present params' do
      it 'return validation passed' do
        content_downloader = described_class.new(params: {})
        expect(content_downloader.valid?).to be true
      end
    end

    context 'when portal_id is present params' do
      context 'when portal is present' do
        it 'return validation passed' do
          content_downloader = described_class.new(params: { portal_id: Account.current.main_portal_from_cache.id})
          expect(content_downloader.valid?).to be true
        end
      end

      context 'when portal is not present' do
        it 'return validation failure' do
          content_downloader = described_class.new(params: { portal_id: Faker::Number.number(digits: 10)})
          expect(content_downloader.valid?).to be false
        end
      end
    end
  end

  describe '#call' do
    context 'when account is in v1' do
      it 'calls the legacy portal content downloader' do
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
        content_downloader = described_class.new(params: { 'portal_id' => Account.current.main_portal_from_cache.id })
        expect_any_instance_of(PortalCustomization::LegacyContentDownload).to receive(:call).at_most(:once)
        content_downloader.call
      end
    end

    context 'when account is in v2' do
      context 'when portal version present' do
        it 'does not call the legacy portal content downloader' do
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
          content_downloader = described_class.new(params: { 'portal_id' => Account.current.main_portal_from_cache.id })
          expect_any_instance_of(PortalCustomization::LegacyContentDownload).not_to receive(:call).at_most(:once)
          content_downloader.call
        end
      end

      context 'when portal version is not present' do
        it 'calls the legacy portal content downloader' do
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
          allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
          content_downloader = described_class.new(params: { 'portal_id' => Account.current.main_portal_from_cache.id })
          expect_any_instance_of(PortalCustomization::LegacyContentDownload).to receive(:call).at_most(:once)
          content_downloader.call
        end
      end
    end
  end
end
