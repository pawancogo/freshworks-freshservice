# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Formserv::FieldOptionsHelper, type: :model do
  # Exercise the concern through ItemFormField (the main includer)
  let(:formula_field) do
    Catalog::ItemFormField.new(
      field_type: 'custom_text',
      label: 'Formula Field'
    )
  end

  describe '#apply_field_options_for_api_to_json' do
    context 'resolve_strip_for_api - formula field so overwrite branch runs' do
      before do
        allow(formula_field).to receive(:formula_field?).and_return(true)
        allow(formula_field).to receive(:attachment_field?).and_return(false)
        allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{x}}' })
        allow(formula_field).to receive(:compute_expression_details_for_api).and_return(nil)
      end

      it 'uses explicit :strip when options include :strip (true)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { strip: true })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(strip: true))
      end

      it 'uses explicit :strip when options include :strip (false)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { strip: false })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(strip: false))
      end

      it 'uses !support_portal_mode when options omit :strip (support_portal_mode: true => strip: false)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { support_portal_mode: true })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(strip: false))
      end

      it 'uses !support_portal_mode when options omit :strip (support_portal_mode: false => strip: true)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { support_portal_mode: false })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(strip: true))
      end
    end

    context 'resolve_include_expression_details_for_api - formula field so overwrite branch runs' do
      before do
        allow(formula_field).to receive(:formula_field?).and_return(true)
        allow(formula_field).to receive(:attachment_field?).and_return(false)
        allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{x}}' })
        allow(formula_field).to receive(:compute_expression_details_for_api).and_return(nil)
      end

      it 'uses explicit :include_expression_details when options include it (true)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { include_expression_details: true })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(include_expression_details: true))
      end

      it 'uses explicit :include_expression_details when options include it (false)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { include_expression_details: false })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(include_expression_details: false))
      end

      it 'uses !!include_formula_metadata when options omit :include_expression_details (true => include_expression_details: true)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { include_formula_metadata: true })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(include_expression_details: true))
      end

      it 'uses !!include_formula_metadata when options omit :include_expression_details (false => include_expression_details: false)' do
        json = { 'field_options' => {} }
        allow(formula_field).to receive(:field_options_for_api).and_return({})
        formula_field.apply_field_options_for_api_to_json(json, { include_formula_metadata: false })
        expect(formula_field).to have_received(:field_options_for_api).with(hash_including(include_expression_details: false))
      end
    end

    context 'when field is not formula or attachment (no overwrite)' do
      before do
        allow(formula_field).to receive(:formula_field?).and_return(false)
        allow(formula_field).to receive(:attachment_field?).and_return(false)
        allow(formula_field).to receive(:field_options).and_return({})
      end

      it 'leaves field_options unchanged (does not call field_options_for_api)' do
        json = { 'field_options' => { 'placeholder' => 'keep me' } }
        formula_field.apply_field_options_for_api_to_json(json)
        expect(json['field_options']).to eq({ 'placeholder' => 'keep me' })
      end
    end

    context 'field_options_key_for_json - json has symbol key' do
      before do
        allow(formula_field).to receive(:formula_field?).and_return(false)
        allow(formula_field).to receive(:attachment_field?).and_return(false)
        allow(formula_field).to receive(:field_options).and_return({})
      end

      it 'writes to :field_options when json has symbol key' do
        json = { field_options: {} }
        formula_field.apply_field_options_for_api_to_json(json)
        expect(json[:field_options]).to eq({})
      end
    end

    context 'apply_field_options_to_nested_fields - use fields when first nested has no dependent' do
      it 'uses fields (not flat_dependent_fields) when first nested field has no field_options dependent' do
        nested_field = Catalog::ItemFormField.new(field_type: 'custom_text', label: 'Nested')
        allow(nested_field).to receive(:formula_field?).and_return(false)
        allow(nested_field).to receive(:attachment_field?).and_return(false)
        allow(nested_field).to receive(:field_options).and_return({})
        parent_field = Catalog::ItemFormField.new(field_type: 'custom_dropdown', label: 'Parent')
        allow(parent_field).to receive(:formula_field?).and_return(false)
        allow(parent_field).to receive(:attachment_field?).and_return(false)
        allow(parent_field).to receive(:field_options).and_return({})
        expect(parent_field).to receive(:fields).and_return([nested_field])
        allow(nested_field).to receive(:id).and_return('nested-id')
        json = {
          'field_options' => {},
          'fields' => [{ 'id' => 'nested-id', 'field_options' => {} }]
        }
        parent_field.apply_field_options_for_api_to_json(json)
        expect(json['fields'].first).to have_key('field_options')
      end
    end

    context 'apply_field_options_to_nested_fields - flat_dependent_fields branch' do
      it 'uses flat_dependent_fields when first nested field has field_options dependent' do
        parent_form = double('parent_form')
        nested_field = double('nested_field', id: 'nested-id')
        parent_field = Catalog::ItemFormField.new(field_type: 'custom_dropdown', label: 'Parent')
        allow(parent_field).to receive(:_parent_form).and_return(parent_form)
        allow(parent_field).to receive(:formula_field?).and_return(false)
        allow(parent_field).to receive(:fields).and_return([])
        allow(parent_form).to receive(:flat_dependent_fields).and_return([nested_field])
        allow(nested_field).to receive(:id).and_return('nested-id')
        allow(nested_field).to receive(:apply_field_options_for_api_to_json)
        json = {
          'field_options' => {},
          'fields' => [{ 'id' => 'nested-id', 'field_options' => { 'dependent' => 'true' } }]
        }
        parent_field.apply_field_options_for_api_to_json(json)
        expect(parent_form).to have_received(:flat_dependent_fields)
        expect(nested_field).to have_received(:apply_field_options_for_api_to_json)
      end

      it 'skips apply when no matching field found for nested entry (detect returns nil)' do
        parent_field = Catalog::ItemFormField.new(field_type: 'custom_dropdown', label: 'Parent')
        allow(parent_field).to receive(:formula_field?).and_return(false)
        allow(parent_field).to receive(:attachment_field?).and_return(false)
        allow(parent_field).to receive(:field_options).and_return({})
        allow(parent_field).to receive(:fields).and_return([])
        json = {
          'field_options' => {},
          'fields' => [{ 'id' => 'unknown-id' }]
        }
        parent_field.apply_field_options_for_api_to_json(json)
        expect(json['fields'].size).to eq(1)
        expect(json['fields'].first).not_to have_key('field_options')
      end

      it 'skips apply when selected_fields is nil (safe navigation else branch)' do
        parent_field = Catalog::ItemFormField.new(field_type: 'custom_dropdown', label: 'Parent')
        allow(parent_field).to receive(:formula_field?).and_return(false)
        allow(parent_field).to receive(:attachment_field?).and_return(false)
        allow(parent_field).to receive(:field_options).and_return({})
        allow(parent_field).to receive(:fields).and_return(nil)
        json = {
          'field_options' => {},
          'fields' => [{ 'id' => 'any-id' }]
        }
        parent_field.apply_field_options_for_api_to_json(json)
        expect(json['fields'].first).not_to have_key('field_options')
      end
    end
  end

  describe '#field_options_for_api' do
    context 'when formula field has evalserv-format expr containing #{' do
      it 'converts evalserv format #{cf_x} to liquid format {{cf_x}}' do
        field = Catalog::ItemFormField.new(field_type: 'custom_text', label: 'FormulaExpr')
        allow(field).to receive(:formula_field?).and_return(true)
        allow(field).to receive(:attachment_field?).and_return(false)
        allow(field).to receive(:field_options).and_return({
          'formula' => 'true',
          'expr' => '#{cf_number_01}+#{cf_decimal_02}'
        })
        allow(field).to receive(:compute_expression_details_for_api).and_return(nil)

        result = field.field_options_for_api(strip: true, include_expression_details: false)
        expect(result['expr']).to eq('{{cf_number_01}}+{{cf_decimal_02}}')
      end
    end
  end
end
