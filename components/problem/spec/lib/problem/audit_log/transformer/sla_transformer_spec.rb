# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/problem/lib/problem/audit_log/transformers/sla_transformer')

RSpec.describe Problem::AuditLog::Transformers::SlaTransformer do
  include Itil::AdminHelper
  let(:transformer) { described_class.new }

  describe '#t' do
    it 'returns the translated string from default' do
      options = {}
      key = 'create.added'
      result = transformer.t(key, options)
      expect(result).to eq("Added ")
    end

    it 'returns the translated string with parent entity' do
      options = { name: Faker::Lorem.characters(number: 5) }
      key = 'create.name'
      result = transformer.t(key, options)
      expect(result).to eq("<p>Created Problem SLA Policy <strong>#{options[:name]}</strong></p>")
    end
  end

  describe '#customised_label_for_priority' do
    it 'returns the translated string for priority field' do
      expected_translation = 'Priority'
      result = transformer.customised_label_for_priority
      expect(result).to eq(expected_translation)
    end
  end

  describe '#get_priority_name' do
    it 'returns the translated priority name' do
      [1, 2, 3, 4, 5].each do |priority|
        result = transformer.get_priority_name(priority)
        expect(result).to eq(I18n.t(Itil::ProblemConstants::PRIORITY_NAMES_BY_KEY[priority]))
      end
    end
  end

  describe '#get_translation_keys' do
    it 'should return empty hash' do
      expect(transformer.get_translation_keys).to eq({})
    end
  end

  describe '#get_custom_field' do
    it 'returns the custom field with the given key' do
      custom_field = create_custom_field('problem')
      result = transformer.get_custom_field(custom_field.name)
      expect(result).to eq(custom_field)
    end

    it 'returns the custom field with the given column name' do
      allow_any_instance_of(Itil::ProblemField).to receive(:global_field?).and_return(true)
      custom_field = create_custom_field('problem')
      result = transformer.get_custom_field(custom_field.column_name)
      expect(result).to eq(custom_field)
    end
  end

  describe '#get_nested_field' do
    it 'returns the nested field with the given key' do
      custom_field = create_custom_field('problem', { field_type: :nested_field })
      allow(Account.current).to receive(:problem_nested_fields_from_cache).and_return([custom_field])
      name = custom_field.nested_fields.first.name
      result = transformer.get_nested_field(name)
      expect(result).to eq(custom_field.nested_fields.first)
    end
  end

  describe '#object_type' do
    it 'returns the object type' do
      expected_object_type = 'problem_sla_policy'.freeze
      result = transformer.object_type
      expect(result).to eq(expected_object_type)
    end
  end
end
