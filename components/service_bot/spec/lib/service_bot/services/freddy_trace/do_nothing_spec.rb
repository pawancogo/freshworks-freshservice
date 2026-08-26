# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::FreddyTrace::DoNothing do
  describe '#call' do
    it 'does nothing' do
      expect(ServiceBot::Services::FreddyTrace::DoNothing.new({}).call).to eq({})
    end
  end
end
