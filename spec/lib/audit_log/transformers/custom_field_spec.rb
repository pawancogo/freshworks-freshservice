# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::CustomField do
  let(:klass) { AuditLog::Transformers::CustomField }

  describe '# create' do
    it "purchase order field create" do
      input_file_path = Rails.root.join('spec/audit_log/custom_field/input/po_field_create.json')
      output_file_path = Rails.root.join('spec/audit_log/custom_field/output/po_field_create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "software field create" do
      input_file_path = Rails.root.join('spec/audit_log/custom_field/input/software_field_create.json')
      output_file_path = Rails.root.join('spec/audit_log/custom_field/output/software_field_create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "create: test coverage" do
      input_file_path = Rails.root.join('spec/audit_log/custom_field/input/create_coverage_1.json')
      output_file_path = Rails.root.join('spec/audit_log/custom_field/output/create_coverage_1.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '# update' do
    it "purchase order field update" do
      input_file_path = Rails.root.join('spec/audit_log/custom_field/input/po_field_update.json')
      output_file_path = Rails.root.join('spec/audit_log/custom_field/output/po_field_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "software field update" do
      input_file_path = Rails.root.join('spec/audit_log/custom_field/input/software_field_update.json')
      output_file_path = Rails.root.join('spec/audit_log/custom_field/output/software_field_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#field_requirement_translation' do
    let(:input_file_path) { Rails.root.join('spec/audit_log/custom_field/input/software_field_update.json') }
    let(:hypertrail_response) { read_json_file(input_file_path) }
    let(:klass_obj) { klass.new(hypertrail_response[:data], {}) }

    context 'when translation key exists' do
      before do
        allow(I18n).to receive(:exists?).and_return(true)
        allow(I18n).to receive(:t).and_return('translated key')
      end

      it 'returns the translated key' do
        expect(klass_obj.send(:field_requirement_translation, 'existing_key', {})).to eq('translated key')
      end
    end

    context 'when translation key does not exist' do
      before do
        allow(I18n).to receive(:exists?).and_return(false)
      end

      it 'returns the key itself' do
        expect(klass_obj.send(:field_requirement_translation, 'non_existing_key', {})).to eq('non_existing_key')
      end
    end
  end
end
