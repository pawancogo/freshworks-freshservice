# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::Msp::RoutingConstraint, type: :unit do
  let(:request) { double }

  context 'with invalid initialization' do
    context 'when mode is missing' do
      it 'raises an ArgumentError' do
        expect { described_class.new({}) }.to raise_error(ArgumentError, 'mode is missing')
      end
    end

    context 'when mode is invalid' do
      it 'raises an ArgumentError' do
        expect { described_class.new(mode: :random) }.to raise_error(ArgumentError, 'invalid mode - random')
      end
    end
  end

  context 'when account current is not set' do
    before { Account.reset_current_account }

    it 'returns false' do
      expect(described_class.new(mode: :itsm).matches?(request)).to be_falsey
    end
  end

  shared_examples 'routing_constraint' do |mode|
    context "when configured mode is #{mode}" do
      context "when account mode is #{mode}", account_mode: mode do
        it 'returns true' do
          expect(described_class.new(mode: mode).matches?(request)).to be_truthy
        end
      end

      context "when account mode is not #{mode}", account_mode: Account.modes.keys.reject { |m| m == mode }.sample do
        it 'returns false' do
          expect(described_class.new(mode: mode).matches?(request)).to be_falsey
        end
      end
    end
  end

  Account.modes.keys.each do |mode|
    include_examples 'routing_constraint', mode
  end
end
