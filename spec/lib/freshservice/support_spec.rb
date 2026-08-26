# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freshservice::Support do
  let(:mock_yml) do
    {
      'email' => {
        'default' => 'support@freshservice-dev.com',
        'msp' => 'support@msp.freshservice-dev.com'
      },
      'url' => {
        'default' => 'https://support.freshservice-dev.com',
        'msp' => 'https://msp.support.freshservice-dev.com'
      },
      'name' => {
        'default' => 'Freshservice',
        'msp' => 'Freshservice for MSPs'
      }
    }
  end

  before do
    allow(YAML).to receive(:safe_load).and_return(mock_yml)
  end

  describe '.email' do

  end

  describe '.url' do

  end

  describe '.name' do
    it 'returns the support name for the current account mode' do
      allow(Account).to receive_message_chain(:current, :mode).and_return('msp')
      expect(described_class.support_name).to eq('Freshservice for MSPs')
    end

    it 'falls back to the default support name if mode is not found' do
      allow(Account).to receive_message_chain(:current, :mode).and_return('unknown_mode')
      expect(described_class.support_name).to eq('Freshservice')
    end

    it 'falls back to the default support name if mode is nil' do
      allow(Account).to receive(:current).and_return(nil)
      expect(described_class.support_name).to eq('Freshservice')
    end
  end
end
