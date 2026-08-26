# frozen_string_literal: true

# Provide a minimal parent to satisfy inheritance without requiring other files
module Shared
  module Services
    module ConditionFilters
      class Base; end
    end
  end
end

require "#{ROOT}/lib/shared/services/condition_filters/itil_modules"

RSpec.describe Shared::Services::ConditionFilters::ItilModules, type: :unit do
  subject(:service) do
    # Bypass initializer dependencies in Base by using allocate and not calling initialize
    described_class.allocate
  end

  describe '#post_process_field_info' do
    it 'pushes top-level field info and returns when nested fields are blank' do
      allow(service).to receive(:push_field_info_to_choices)
      blank_nested = double('NestedFields', blank?: true)
      field_info = { key: 'value', nested_field_detailed_info: blank_nested }

      expect(service).to receive(:push_field_info_to_choices).with({ key: 'value' })

      service.send(:post_process_field_info, field_info)

      expect(field_info).to eq({ key: 'value' })
    end

    it 'pushes top-level field info and each nested field when present' do
      allow(service).to receive(:push_field_info_to_choices)
      nested1 = { id: 1 }
      nested2 = { id: 2 }
      nested_enumerator = double('NestedFields', blank?: false)
      allow(nested_enumerator).to receive(:each).and_yield(nested1).and_yield(nested2)

      field_info = { name: 'parent', nested_field_detailed_info: nested_enumerator }

      expect(service).to receive(:push_field_info_to_choices).with({ name: 'parent' }).ordered
      expect(service).to receive(:push_field_info_to_choices).with(nested1).ordered
      expect(service).to receive(:push_field_info_to_choices).with(nested2).ordered

      service.send(:post_process_field_info, field_info)

      expect(field_info).to eq({ name: 'parent' })
    end
  end
end
