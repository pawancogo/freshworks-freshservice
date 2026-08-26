# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Catalog::ItemApiMethods, type: :model do
  let(:dummy_class) do
    Class.new do
      include Catalog::ItemApiMethods
    end
  end

  let(:helper) { dummy_class.new }
  let(:account) { Account.current }

  describe '#strip_validation_keys_from_field_options!' do
    it 'returns without mutating when opts is nil' do
      expect { helper.strip_validation_keys_from_field_options!(nil) }.not_to raise_error
    end

    it 'returns without mutating when opts is blank' do
      opts = {}
      helper.strip_validation_keys_from_field_options!(opts)
      expect(opts).to eq({})
    end

    it 'removes custom validation keys as string and symbol keys' do
      opts = {
        'validation_constraint' => 'presence',
        'validation_error_message' => 'Required',
        'validation_type' => 'text',
        'validation_constraint' => 'dup',
        'label' => 'Name'
      }
      helper.strip_validation_keys_from_field_options!(opts)
      expect(opts).to eq('label' => 'Name')
    end
  end

  describe '#strip_validation_keys_from_fields!' do
    it 'returns when fields is nil' do
      expect { helper.strip_validation_keys_from_fields!(nil) }.not_to raise_error
    end

    it 'strips validation keys from field_options and nested fields' do
      fields = [
        {
          'field_options' => {
            'validation_constraint' => 'max_length',
            'name' => 'f1'
          },
          'fields' => [
            {
              'field_options' => {
                'validation_type' => 'number',
                'hint' => 'x'
              }
            }
          ]
        }
      ]
      helper.strip_validation_keys_from_fields!(fields)
      expect(fields[0]['field_options']).to eq('name' => 'f1')
      expect(fields[0]['fields'][0]['field_options']).to eq('hint' => 'x')
    end

    it 'recurses into nested fields when nested key is a symbol' do
      fields = [
        {
          'field_options' => { 'validation_constraint' => 'x', 'label' => 'parent' },
          :fields => [
            { 'field_options' => { 'validation_error_message' => 'e', 'id' => 'child' } }
          ]
        }
      ]
      helper.strip_validation_keys_from_fields!(fields)
      expect(fields[0]['field_options']).to eq('label' => 'parent')
      expect(fields[0][:fields][0]['field_options']).to eq('id' => 'child')
    end
  end

  describe '#process_section_fields_validation_keys' do
    it 'returns when sections are missing' do
      expect { helper.process_section_fields_validation_keys({}) }.not_to raise_error
    end

    it 'returns when sections is not an Array' do
      field = { 'sections' => { 'fields' => [] } }
      expect { helper.process_section_fields_validation_keys(field) }.not_to raise_error
      expect(field['sections']).to eq('fields' => [])
    end

    it 'reads sections from string or symbol key' do
      sections = [
        { 'fields' => [{ 'field_options' => { 'validation_constraint' => 'x', 'id' => '1' } }] }
      ]
      helper.process_section_fields_validation_keys('sections' => sections)
      expect(sections[0]['fields'][0]['field_options']).to eq('id' => '1')

      sections2 = [
        { 'fields' => [{ 'field_options' => { 'validation_type' => 'y', 'id' => '2' } }] }
      ]
      helper.process_section_fields_validation_keys(sections: sections2)
      expect(sections2[0]['fields'][0]['field_options']).to eq('id' => '2')
    end

    it 'strips validation keys from each section fields array' do
      field = {
        'sections' => [
          {
            'fields' => [
              { 'field_options' => { 'validation_error_message' => 'bad', 'name' => 'a' } }
            ]
          },
          {
            'fields' => [
              { 'field_options' => { 'validation_constraint' => 'req', 'hint' => 'h' } }
            ]
          }
        ]
      }
      helper.process_section_fields_validation_keys(field)
      expect(field['sections'][0]['fields'][0]['field_options']).to eq('name' => 'a')
      expect(field['sections'][1]['fields'][0]['field_options']).to eq('hint' => 'h')
    end
  end

  def field_of(type_token)
    { 'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[type_token] }
  end

  describe '#field_feature_unsupported?' do
    context 'for custom_rich_text' do
      it 'returns false when all required flags are enabled' do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_rich_text))).to be(false)
      end

      it 'returns true when rte_fields feature is disabled' do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_rich_text))).to be(true)
      end

      it 'returns true when itsm_sr_new_fields flag is disabled' do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(false)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_rich_text))).to be(true)
      end

      it 'returns true when support_v2 is disabled' do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(false)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_rich_text))).to be(true)
      end
    end

    context 'for custom_attachment' do
      it 'returns false when all required flags are enabled' do
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_attachment))).to be(false)
      end

      it 'returns true when formula_attachment_fields feature is disabled' do
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_attachment))).to be(true)
      end

      it 'returns true when itsm_sr_new_fields flag is disabled' do
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(false)
        allow(account).to receive(:support_v2?).and_return(true)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_attachment))).to be(true)
      end

      it 'returns true when support_v2 is disabled' do
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(account).to receive(:support_v2?).and_return(false)

        expect(helper.send(:field_feature_unsupported?, field_of(:custom_attachment))).to be(true)
      end
    end

    context 'for other field types' do
      it 'returns false' do
        expect(helper.send(:field_feature_unsupported?, field_of(:custom_text))).to be(false)
      end
    end
  end

  # Note: Expression conversion methods moved to FormService::Formula::ExpressionHelper
  # Comprehensive tests are now in spec/lib/form_service/formula/expression_helper_spec.rb
  describe 'expression conversion methods from ExpressionHelper' do
    it 'includes FormService::Formula::ExpressionHelper' do
      expect(Catalog::ItemApiMethods.included_modules).to include(FormService::Formula::ExpressionHelper)
    end

    it 'can call convert_expr_to_liquid_in_fields_json' do
      fields_json = [
        { 'field_options' => { 'expr' => '#{test}' } }
      ]

      helper.send(:convert_expr_to_liquid_in_fields_json, fields_json)

      expect(fields_json[0]['field_options']['expr']).to eq('{{test}}')
    end
  end

  describe '#construct_applicable_to_workspace_id', account_mode: :msp do
    context 'when msp client acl is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        allow(User).to receive(:current).and_return(nil)
      end

      it 'returns the applicable to workspace id' do
        expect(helper.send(:construct_applicable_to_workspace_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, true)).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      end
    end
  end
end
