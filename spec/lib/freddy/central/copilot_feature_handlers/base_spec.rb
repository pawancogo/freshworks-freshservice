# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::CopilotFeatureHandlers::Base, type: :unit do
  let(:account) { instance_double(Account, id: 1) }

  describe '.param_keys' do
    it 'defaults to an empty list so updates are not filtered by param key' do
      expect(described_class.param_keys).to eq([])
    end
  end

  describe '#call' do
    it 'raises NotImplementedError for subclasses that do not override #call' do
      instance = described_class.new(account: account)

      expect do
        instance.call(action: :create)
      end.to raise_error(NotImplementedError, /must implement #call/)
    end
  end
end
