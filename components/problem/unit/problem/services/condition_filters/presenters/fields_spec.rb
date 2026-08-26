# frozen_string_literal: true

# Provide minimal Base presenter constant only (no methods); stub in tests
module Shared
  module Services
    module ConditionFilters
      module Presenters
        class Base; end unless defined?(Shared::Services::ConditionFilters::Presenters::Base)
        class ItilModuleFields < Base; end unless defined?(Shared::Services::ConditionFilters::Presenters::ItilModuleFields)
      end
    end
  end
end

require "#{ROOT}/components/problem/lib/problem/services/condition_filters/presenters/fields"

RSpec.describe Problem::Services::ConditionFilters::Presenters::Fields, type: :unit do
  let(:field) { double('Field') }
  subject(:presenter) { described_class.allocate.tap { |p| allow(p).to receive(:field).and_return(field) } }

  describe '#label' do
    it 'returns default_fields_label when default_field? is true' do
      allow(field).to receive(:is_default_field?).and_return(true)
      expect(field).to receive(:get_label_name).with(field, :problem).and_return('Default Label')
      expect(presenter.label).to eq('Default Label')
    end

    it 'returns custom_fields_label via CustomTranslate when not default' do
      allow(field).to receive(:is_default_field?).and_return(false)
      allow(field).to receive(:label).and_return('LBL')
      custom_translate = Module.new
      def custom_translate.label(val); "Tr:#{val}"; end
      stub_const('CustomTranslate', custom_translate)
      # html_safe should be callable; simulate returning same string
      String.class_eval { def html_safe; self; end } unless ''.respond_to?(:html_safe)

      expect(presenter.label).to eq('Tr:LBL')
    end
  end
end
