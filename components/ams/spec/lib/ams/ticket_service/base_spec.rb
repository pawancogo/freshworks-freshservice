# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ams::TicketService::Base do
  class DummyTicketService < Ams::TicketService::Base
    def call
      "Child class implementation"
    end
  end

  describe '#call' do
    it 'calls the overridden method in the child class' do
      params = { some: 'params' }
      dummy_service = DummyTicketService.new(params)

      result = dummy_service.call

      expect(result).to eq("Child class implementation")
    end

    it 'raises NotImplementedError if call is not implemented in the child class' do
      class AnotherDummyTicketService < Ams::TicketService::Base
      end

      params = { some: 'params' }
      another_dummy_service = AnotherDummyTicketService.new(params)

      expect { another_dummy_service.call }.to raise_error(NotImplementedError, 'Missing Method Implementation')
    end
  end
end
