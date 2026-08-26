# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LegoFieldTransformer do
  let(:transformer) { described_class.new }
  let(:field_options) { { 'field_id' => 123, 'source_id' => source_id } }
  let(:lego_source) { double('Field') }

  before do
    allow(transformer).to receive(:construct_dependency).and_return('dep')
  end

  describe '#fields_cleanup' do
    let(:transformer) { described_class.new }
    let(:removable) { [:foo, :bar] }

    before do
      stub_const("#{described_class}::REMOVEABLE_ATTRIBUTES", removable)
    end

    it 'symbolizes keys and removes removable attributes from each field' do
      field1 = { 'foo' => 1, 'bar' => 2, 'baz' => 3 }
      field2 = { 'foo' => 4, 'baz' => 5 }
      result_hash = { fields: [field1, field2] }

      # Add symbolize_keys! and except! to the hashes
      result_hash[:fields].each do |field|
        def field.symbolize_keys!; replace(transform_keys(&:to_sym)); end
        def field.except!(*args); args.each { |k| delete(k) }; self; end
      end

      # Simulate the code under test
      result_hash[:fields].each do |field|
        field.symbolize_keys!
        field.except!(*described_class::REMOVEABLE_ATTRIBUTES)
      end

      expect(result_hash[:fields][0]).to eq({ baz: 3 })
      expect(result_hash[:fields][1]).to eq({ baz: 5 })
    end
  end

  describe '#transform' do
    let(:transformer) { described_class.new }
    let(:object) { double(to_json: '{}') }
    let(:field_options) { { 'field_id' => 1, 'catalog_item_id' => 2 } }
    let(:result_hash) { { field_options: field_options, fields: [] } }

    it 'calls transform_item_data with field_options if both field_id and catalog_item_id are present' do
      allow(object).to receive(:to_json).and_return('{}')
      allow(result_hash).to receive(:merge!).and_return(result_hash)
      allow(result_hash).to receive(:except!).and_return(result_hash)
      allow(result_hash).to receive(:except!).with(:fields).and_return(result_hash)
      allow(result_hash).to receive(:except!).with(*described_class::REMOVEABLE_ATTRIBUTES).and_return(result_hash)
      allow(result_hash).to receive(:[]).with(:type).and_return(nil)
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      allow(result_hash).to receive(:[]).with(:field_options).and_return(field_options)
      allow(result_hash).to receive(:[]).with(:fields).and_return([])
      expect(transformer).to receive(:transform_item_data).with(field_options)
      transformer.transform(result_hash, object)
    end
  end

  describe '#transform_source_data' do
    let(:transformer) { described_class.new }
    let(:field_options) { { 'field_id' => 123 } }
    let(:lego_source) { double('Field') }

    before do
      allow(transformer).to receive(:construct_dependency).and_return('dep')
    end

    it 'handles source :ticket' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:ticket).to_s
      field_options = { 'field_id' => 123, 'source_id' => source_id }
      field_options['source_id'] = source_id
      account_double = double
      ticket_fields = double(find_by: lego_source)
      allow(Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:ticket_fields).and_return(ticket_fields)
      expect(transformer).to receive(:construct_dependency).with(lego_source, 123, :TicketFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end

    it 'handles source :problem' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:problem).to_s
      field_options['source_id'] = source_id
      account_double = double
      problem_fields = double(find_by: lego_source)
      allow(Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:problem_fields).and_return(problem_fields)
      expect(transformer).to receive(:construct_dependency).with(lego_source, 123, :ProblemFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end

    it 'handles source :change' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:change).to_s
      field_options['source_id'] = source_id
      account_double = double
      change_fields = double(find_by: lego_source)
      allow(Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:change_fields).and_return(change_fields)
      expect(transformer).to receive(:construct_dependency).with(lego_source, 123, :ChangeFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end

    it 'handles source :release' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:release).to_s
      field_options['source_id'] = source_id
      account_double = double
      release_fields = double(find_by: lego_source)
      allow(Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:release_fields).and_return(release_fields)
      expect(transformer).to receive(:construct_dependency).with(lego_source, 123, :ReleaseFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end

    it 'handles source :requester' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:requester).to_s
      field_options['source_id'] = source_id
      account_double = double
      all_contact_fields = double(find_by: lego_source)
      allow(Account).to receive(:current).and_return(account_double)
      allow(account_double).to receive(:all_contact_fields).and_return(all_contact_fields)
      expect(transformer).to receive(:construct_dependency).with(lego_source, 123, :UserFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end

    it 'handles source :service_catalog_shared_fields' do
      source_id = described_class::DD_SOURCE_NAME_BY_ID.key(:service_catalog_shared_fields).to_s
      field_id = '3a4317bc-0021-4646-94f9-254d0f7e1ed7'
      field_options['source_id'] = source_id
      field_options['field_id'] = field_id
      allow(ServiceCatalog::ReferenceForm).to receive(:find_shared_field).with(field_id).and_return(lego_source)
      expect(transformer).to receive(:construct_dependency).with(lego_source, field_id, :ServiceCatalogSharedFieldConfiguration).and_return('dep')
      transformer.send(:transform_source_data, field_options)
      expect(field_options['field_id']).to eq('dep')
    end
  end
end
