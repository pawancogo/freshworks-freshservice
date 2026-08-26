# frozen_string_literal: true

require 'spec_helper'

# Classification: Low Importance
# Type: Contract
# Scenario: Base step is abstract
# Impact: Subclasses must implement #call
RSpec.describe Problem::Formserv::ComparisonSteps::Base, type: :feature do
  describe '#call' do
    it 'raises NotImplementedError' do
      instance = described_class.new([], [], {})
      expect { instance.call }.to raise_error(NotImplementedError)
    end
  end
end
