# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::IntentHandlerRegistry, type: :unit do
  describe '.fetch' do
    it 'returns the correct handler class for solution_article' do
      handler_class = described_class.fetch(:solution_article)
      expect(handler_class).to eq(ServiceBot::Portal::Handlers::SolutionArticleHandler)
    end

    it 'returns the correct handler class for simple_message' do
      handler_class = described_class.fetch(:simple_message)
      expect(handler_class).to eq(ServiceBot::Portal::Handlers::SimpleMessageHandler)
    end

    it 'raises KeyError for an unknown handler' do
      expect do
        described_class.fetch(:unknown_template)
      end.to raise_error(KeyError)
    end
  end
end
