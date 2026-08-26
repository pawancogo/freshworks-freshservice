# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::VaPortalConfigHelper, type: :helper do
  describe '#initialize' do
    it 'processes configuration correctly' do
      config = {
        testing_mode: true,
        enabled: false,
        testing_group: {
          users: [1, 2],
          start_date: '2025-01-01T00:00:00Z'
        }
      }
      helper = described_class.new(config)

      expect(helper.testing_mode).to be true
      expect(helper.enabled).to be false
      expect(helper.testing_group[:users]).to eq([1, 2])
    end

    it 'falls back to va_testing_config testing_mode when config testing_mode is nil' do
      va_config = { testing_mode: true }
      helper = described_class.new({}, va_config)

      expect(helper.testing_mode).to be true
    end

    it 'uses config testing_mode over va_testing_config fallback' do
      va_config = { testing_mode: true }
      helper = described_class.new({ testing_mode: false }, va_config)

      expect(helper.testing_mode).to be false
    end

    it 'defaults to nil when neither config nor va_testing_config provide testing_mode' do
      helper = described_class.new({})
      expect(helper.testing_mode).to be_nil
    end

    it 'handles config without with_indifferent_access' do
      config = double('Config', :[] => nil)
      allow(config).to receive(:respond_to?).with(:with_indifferent_access).and_return(false)
      helper = described_class.new(config)
      expect(helper.testing_mode).to be_nil
    end

    it 'handles nil testing_group' do
      helper = described_class.new({ testing_group: nil })
      expect(helper.testing_group).to eq({})
    end

    it 'normalizes users array' do
      helper = described_class.new({ testing_group: { users: [1, nil] } })
      expect(helper.testing_group[:users]).to eq([1])
    end

    it 'converts non-array users to array' do
      helper = described_class.new({ testing_group: { users: '1' } })
      expect(helper.testing_group[:users]).to eq([1])
    end

    it 'splits comma-separated users string safely and normalizes values' do
      helper = described_class.new({ testing_group: { users: '1, 2 , , 3' } })
      expect(helper.testing_group[:users]).to eq([1, 2, 3])
    end
  end

  describe '#as_json' do
    it 'includes all attributes when present' do
      config = {
        testing_mode: true,
        enabled: false,
        testing_group: { users: [1] }
      }
      helper = described_class.new(config)
      json = helper.as_json

      expect(json[:testing_mode]).to be true
      expect(json[:enabled]).to be false
      expect(json[:testing_group]).to eq({ 'users' => [1] })
    end

    it 'excludes testing_group when blank' do
      helper = described_class.new({ testing_mode: true })
      json = helper.as_json

      expect(json).to have_key(:testing_mode)
      expect(json).not_to have_key(:testing_group)
    end

    it 'handles users key with nil value' do
      helper = described_class.new({ testing_group: { start_date: '2025-08-17T10:30:00Z' } })
      expect(helper.testing_group).not_to have_key(:users)
    end
  end
end
