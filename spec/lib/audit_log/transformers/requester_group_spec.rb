# frozen_string_literal: true
require 'spec_helper'

describe AuditLog::Transformers::RequesterGroup do
  let(:klass) { AuditLog::Transformers::RequesterGroup }

  describe '# create' do
    it "requester group create with conditional member addition" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/create_with_conditional_member_addition.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/create_with_conditional_member_addition.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group create with manual member addition" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/create_with_manual_member_addition.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/create_with_manual_member_addition.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group create with manual member addition and msp_enabled? = true" do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/create_with_msp_enabled.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/create_with_msp_enabled.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '# update' do
    it "requester group update" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/update_1.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/update_1.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group update => conditions changes from none to something" do
      allow_any_instance_of(Account).to receive_message_chain(:contact_form, :custom_dropdown_contact_fields).and_return([
                                                                                                                           OpenStruct.new(name: 'cf_custom_field_1', label: 'Custom Field 1', choices: [OpenStruct.new(name: 'choice_1'), OpenStruct.new(name: 'choice_2')])
                                                                                                                         ])
      allow_any_instance_of(Account).to receive_message_chain(:contact_form, :custom_string_contact_fields).and_return([
                                                                                                                         OpenStruct.new(name: 'cf_custom_field_2', label: 'Custom Field 2')
                                                                                                                       ])
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/update_2.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/update_2.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group update => conditions changes from something to none" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/update_3.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/update_3.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group update => conditions changes whrere old and new changes are blank" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/update_4.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/update_4.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it "requester group update => conditions changes where diff is blank" do
      input_file_path = Rails.root.join('spec/audit_log/requester_group/input/update_5.json')
      output_file_path = Rails.root.join('spec/audit_log/requester_group/output/update_5.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#initialize' do
    let(:input_file_path) { Rails.root.join('spec/audit_log/requester_group/input/create_with_manual_member_addition.json') }
    let(:hypertrail_response) { read_json_file(input_file_path) }

    context 'when module_key exists in I18n translations' do
      it 'sets @module_name to the translated value' do
        allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
        allow(I18n).to receive(:exists?).with('js_translations.audit_logs.transformer.object_type.msp_requestergroup').and_return(true)
        allow(I18n).to receive(:exists?).and_call_original
        transformer = klass.new(hypertrail_response[:data], {})
        expect(transformer.instance_variable_get(:@module_name)).to eq('Contact Group')
      end
    end

    context 'when module_key does not exist in I18n translations' do
      before do
        allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
        allow(I18n).to receive(:exists?).and_return(false)
      end

      it 'sets @module_name to the entry content type' do
        transformer = klass.new(hypertrail_response[:data], {})
        expect(transformer.instance_variable_get(:@module_name)).to eq('itil_requestergroup')
      end
    end
  end

  context 'when custom fields are present' do
    let(:input_file_path) { Rails.root.join('spec/audit_log/requester_group/input/create_with_manual_member_addition.json') }
    let(:hypertrail_response) { read_json_file(input_file_path) }
    before do
      allow_any_instance_of(Account).to receive_message_chain(:contact_form, :custom_dropdown_contact_fields).and_return([
                                                                                                                           OpenStruct.new(name: 'custom_field_1', label: 'Custom Field 1', choices: [OpenStruct.new(name: 'choice_1'), OpenStruct.new(name: 'choice_2')])
                                                                                                                         ])
      allow_any_instance_of(Account).to receive_message_chain(:contact_form, :custom_string_contact_fields).and_return([
                                                                                                                         OpenStruct.new(name: 'custom_field_2', label: 'Custom Field 2')
                                                                                                                       ])
    end

    it 'includes custom dropdown and string fields in the filter hash' do
      transformer = klass.new(hypertrail_response[:data], {})
      filter_hash = transformer.send(:get_filter_config_data)

      expect(filter_hash).to include(
                               hash_including(name: 'custom_field_1', label: 'Custom Field 1', choices: { '' => 'None', 'choice_1' => 'choice_1', 'choice_2' => 'choice_2' })
                             )
      expect(filter_hash).to include(
                               hash_including(name: 'custom_field_2', label: 'Custom Field 2', choices: [])
                             )
    end
  end
end
