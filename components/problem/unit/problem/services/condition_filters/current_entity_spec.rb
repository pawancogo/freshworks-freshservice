# frozen_string_literal: true

require "#{ROOT}/components/problem/lib/problem/services/condition_filters/current_entity"

RSpec.describe Problem::Services::ConditionFilters::CurrentEntity, type: :unit do
  subject(:service) { described_class.allocate }

  describe 'inheritance' do
    it 'inherits from Problem::Services::ConditionFilters::Base' do
      expect(described_class < Problem::Services::ConditionFilters::Base).to eq(true)
    end
  end

  describe '#module_name' do
    it 'returns :current_entity' do
      expect(service.send(:module_name)).to eq(:current_entity)
    end

    it 'is a private method' do
      expect { service.module_name }.to raise_error(NoMethodError)
    end
  end

  describe '#current_module' do
    it 'returns :problem' do
      expect(service.send(:current_module)).to eq(:problem)
    end

    it 'is a private method' do
      expect { service.current_module }.to raise_error(NoMethodError)
    end
  end

  describe '#module_label' do
    it 'translates using I18n with problem_current_entity key' do
      stub_const('I18n', Module.new) unless defined?(I18n)
      expect(I18n).to receive(:t).with('js_translations.business_rules.filter_component.problem_current_entity').and_return('label')
      expect(service.send(:module_label)).to eq('label')
    end

    it 'is a private method' do
      expect { service.module_label }.to raise_error(NoMethodError)
    end
  end
end
