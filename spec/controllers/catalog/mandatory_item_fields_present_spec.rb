# frozen_string_literal: true
RSpec.describe Catalog::MandatoryItemFieldsPresent do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @category = create_service_category
  end

  describe '#call' do

    let(:field) do
      {
        name: 'my_field',
        field_type: 'custom_dropdown',
        required: true,
        field_options:
        {
          requester_can_edit: 'true'
        },
        sections: [
          {
            name: 'section1',
            required: true
          },
          {
            name: 'section2',
            required: false
          }
        ]
      }
    end

    let(:params) do {
        requested_item_values: {
          '999' => {
            requested_item_value_attributes: {
              my_field: 'my_value'
            }
          }
        }
      }
    end

    subject { Catalog::MandatoryItemFieldsPresent.new(params: params, item: item) }

    let(:item) { double('item', display_id: '999', custom_field_as_json_v2: [field]) }

    describe '#names_from_section' do
      context 'when user passed input for the field' do
        it 'call the section class to fetch the mandatory names' do
          expect(subject.send(:call)).to be true
        end

        it 'returns an array with the mandatory field name' do
          expect(subject.send(:names_from_section, field)).to eq(['my_field'])
        end
      end

      context 'when the field is not required' do
        let(:field) { { name: 'my_field', field_type: 'custom_dropdown', required: false } }

        it 'returns an empty array' do
          expect(subject.send(:names_from_section, field)).to eq([])
        end
      end

      context 'when the field does not have sections' do
        let(:field) { { name: 'my_field', field_type: 'text', required: true } }

        it 'returns an array with the mandatory field name' do
          expect(subject.send(:names_from_section, field)).to eq(['my_field'])
        end
      end
    end

    describe '#names_from_dependent' do
      let(:field) { { field_type: 'nested_field', required: true, field_options: { requester_can_edit: false }, name: 'field1', nested_field_choices: [['cataegory', 'category', []]], nested_fields: [{ name: 'cf_02_leveeel2_1' }, { name: 'cf_01_level333_1' }] } }
      let(:params) { { requested_item_values: { '999' => { requested_item_value_attributes: { 'field1': 'test' } } } } }

      context 'when dependent field is mandatory' do
        it 'return an emtpy array' do
          expect(subject.send(:names_from_dependent, field)).to eq(['field1'])
        end

        it 'call the dependent class to fetch the mandatory names' do
          expect(subject.send(:call)).to be true
        end
      end

      context 'when dependent field is not mandatory' do
        let(:field) { { field_type: 'nested_field', required: false } }

        it 'return the field name' do
          expect(subject.send(:names_from_dependent, field)).to eq([])
        end
      end
    end

    describe 'common cases' do
      context 'when item not have any field' do
        it 'return an empty hash' do
          allow(subject).to receive(:user_passed_input).and_return(nil)
          expect(subject.send(:processed_user_passed_fields)).to eq({})
        end

        it 'returns nil if user input not present' do
          expect(Catalog::MandatoryItemFieldsPresent.new(params: { requested_item_values: { '999' => {} } }, item: item).send(:user_passed_input)).to eq(nil)
        end
      end

      context 'other non manatory field' do
        it 'give empty array when field is not mandatory' do
          field = { name: 'my_field', field_type: 'text', field_options: { requester_can_edit: 'false' }, required: false }
          expect(subject.send(:mandatory_name_based_on_field_type, field)).to eq([])
        end
      end

      context 'when field not editable by requester' do
        it 'return no name' do
          field = { name: 'my_field', field_type: 'text', field_options: { requester_can_edit: 'true' }, required: false }
          expect(subject.send(:mandatory_name_based_on_field_type, field)).to eq([])
        end
      end

      context 'other manatory field' do
        it 'give field name when field is mandatory' do
          field = { name: 'my_field', field_type: 'text', field_options: { requester_can_edit: 'true' }, required: true }
          expect(subject.send(:mandatory_name_based_on_field_type, field)).to eq('my_field')
        end
      end
    end
  end
end
