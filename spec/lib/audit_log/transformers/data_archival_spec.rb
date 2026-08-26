# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::Config do
  shared_examples :data_archival_transformer do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'data_archival', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'data_archival', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      config_transformer = described_class.new(case_inputs["data"].deep_symbolize_keys!, {})
      transformer_instance = config_transformer.instance_variable_get(:@transformer)
      if action == 'nil_transformer'
        expect { transformer_instance.transform[:changes] }.to raise_error(NoMethodError, /undefined method 'transform' for nil/)
      else
        actual_result = transformer_instance.transform[:changes]
        expect(actual_result).to match(expected_result)
      end
    end
  end

  describe "update" do
    it_behaves_like :data_archival_transformer, 'update'
  end

  describe "nil transformer" do
    it_behaves_like :data_archival_transformer, 'nil_transformer'
  end

  describe '#transform_description' do
    let(:entry) do
      {
        content: {
          properties: {
            config_type_name: 'archival',
            name:"dummy"
          }
        },
        account_id: '1',
      }
    end
    let(:options) { {} }
    let(:transformer) { described_class.new(entry, options) }

    context 'when transformer is not nil' do
      it 'calls transform_description on the transformer' do
        expect_any_instance_of(AuditLog::Transformers::DataArchival).to receive(:transform_description)
        transformer.transform_description
      end
    end

    context 'when transformer is nil' do
      it 'returns early' do
        transformer.instance_variable_set(:@transformer, nil)
        expect(transformer.transform_description).to be_nil
      end
    end

    context 'when transformer is not nil' do
      it 'calls object_type on the transformer' do
        expect_any_instance_of(AuditLog::Transformers::DataArchival).to receive(:object_type).with('content')
        transformer.object_type('content')
      end
    end
  end
end
