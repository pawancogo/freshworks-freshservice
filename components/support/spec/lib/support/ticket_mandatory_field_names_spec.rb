# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ::Support::TicketMandatoryFieldNames do
  include Ticket::TicketFieldsSpecHelper

  describe '#call' do
    context 'when the field has sections' do
      context 'when field is also mandatory' do
        it 'returns field and its mandatory section fields' do
          dropdown_field = create_custom_dropdown_field_and_add_section({name: 'dropdowntest', required_in_portal: true})
          text_field = create_custom_field_ticket('myfieldtest', :number, { required: true, required_in_portal: true })
          link_custom_field_to_section_field(dropdown_field, text_field)
          dropdown_field.reload
          instance = ::Support::TicketMandatoryFieldNames.new(params: {'dropdowntest_1' => 'First Choice'}, field: dropdown_field)
          expect(instance.call).to eq(%w[dropdowntest_1 myfieldtest_1])
        end

        context 'when field has no mandatory section fields' do
          it 'only returns field' do
            dropdown_field = create_custom_dropdown_field_and_add_section({name: 'dropdowntest', required_in_portal: true})
            text_field = create_custom_field_ticket('myfieldtest', :number, { required: true })
            link_custom_field_to_section_field(dropdown_field, text_field)
            dropdown_field.reload
            instance = ::Support::TicketMandatoryFieldNames.new(params: {'dropdowntest_1' => 'First Choice'}, field: dropdown_field)
            expect(instance.call).to eq(['dropdowntest_1', nil])
          end
        end
      end

      context 'when field is not mandatory' do
        it 'it returns only its mandatory section fields' do
          dropdown_field = create_custom_dropdown_field_and_add_section({name: 'dropdowntest'})
          text_field = create_custom_field_ticket('myfieldtest', :number, { required: true, required_in_portal: true })
          link_custom_field_to_section_field(dropdown_field, text_field)
          dropdown_field.reload
          instance = ::Support::TicketMandatoryFieldNames.new(params: {'dropdowntest_1' => 'First Choice'}, field: dropdown_field)
          expect(instance.call).to eq(['myfieldtest_1'])
        end
      end

      context 'when user selected section is not present' do
        it 'returns the field name' do
          dropdown_field = create_custom_dropdown_field_and_add_section({name: 'dropdowntest'})
          instance = ::Support::TicketMandatoryFieldNames.new(params: {}, field: dropdown_field)
          expect(instance.call).to eq([])
        end
      end

      context 'when field is not mandatory' do
        it 'it returns only its mandatory section fields' do
          dropdown_field = create_custom_dropdown_field_and_add_section({name: 'dropdowntest'})
          text_field = create_custom_field_ticket('myfieldtest', :number, { required: true, required_in_portal: true })
          link_custom_field_to_section_field(dropdown_field, text_field)
          dropdown_field.reload
          instance = ::Support::TicketMandatoryFieldNames.new(params: {'dropdowntest_1' => 'First Choice'}, field: dropdown_field)
          expect(instance.call).to eq(['myfieldtest_1'])
        end
      end
    end

    context 'when field does not have sections' do
      context 'when field is required in portal and is not a section field' do
        it 'returns the field name' do
          text_field = create_custom_field_ticket('myfieldtest', :number, { required: true, required_in_portal: true })
          instance = ::Support::TicketMandatoryFieldNames.new(params: {}, field: text_field)
          expect(instance.call).to eq(text_field.name)
        end
      end

      context 'when field is not required in portal' do
        it 'field name is not returned' do
          text_field = create_custom_field_ticket('myfieldtest', :number, { required: true })
          instance = ::Support::TicketMandatoryFieldNames.new(params: {}, field: text_field)
          expect(instance.call).to eq(nil)
        end
      end
    end
  end
end
