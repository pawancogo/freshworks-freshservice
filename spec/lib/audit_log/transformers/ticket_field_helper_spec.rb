# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::TicketFieldsHelper do
  let(:dummy_class) { Class.new { include AuditLog::Transformers::TicketFieldsHelper } }
  let(:helper) { dummy_class.new }

  describe '#translate_ticket_field_value' do
    context 'when field name is add_comment' do
      it 'returns the comment as a string' do
        field = { name: 'add_comment', comment: 'This is a comment' }
        expect(helper.translate_ticket_field_value(field)).to eq('This is a comment')
      end

      it 'returns nil if comment is nil' do
        field = { name: 'add_comment', comment: nil }
        expect(helper.translate_ticket_field_value(field)).to eq(nil)
      end
    end

    context 'when field name is status' do
      it 'returns the translated status in lowercase' do
        field = { name: 'status', value: 1 }
        allow(Ticket::TicketField::TicketStatus::DEFAULT_STATUSES).to receive(:[]).with(1).and_return('OPEN')
        allow(I18n).to receive(:t).with('open').and_return('open')
        expect(helper.translate_ticket_field_value(field)).to eq('open')
      end

      it 'returns a missing translation message if value is nil' do
        field = { name: 'status', value: nil }
        expect(helper.translate_ticket_field_value(field)).to eq("Translation missing: en.no key")
      end
    end
  end

  describe '#get_value_from_lookup_field' do
    context 'when ticket field is a multi lookup field' do
      it 'returns the joined values from lookup' do
        ticket_field = double('TicketField', multi_lookup_field?: true)
        allow(helper).to receive(:lookup_field_values).with(ticket_field, %w[value1 value2], true).and_return([{ value: 'Value 1' }, { value: 'Value 2' }])
        expect(helper.get_value_from_lookup_field(ticket_field, 'value1,value2')).to eq('Value 1, Value 2')
      end
    end

    context 'when ticket field is not a multi lookup field' do
      it 'returns the value from lookup' do
        ticket_field = double('TicketField', multi_lookup_field?: false)
        allow(helper).to receive(:lookup_field_values).with(ticket_field, 'value1', false).and_return({ value: 'Value 1' })
        expect(helper.get_value_from_lookup_field(ticket_field, 'value1')).to eq('Value 1')
      end
    end
  end

  describe '#custom_ticket_field_value' do

    context 'when ticket field is an all lookup field' do
      it 'calls get_value_from_lookup_field' do
        ticket_field = double('TicketField', field_type: 'custom_lookup', all_lookup_field?: true, selectable_fields?: false)
        allow(helper).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(helper).to receive(:get_value_from_lookup_field).with(ticket_field, 'field_value')
        helper.custom_ticket_field_value(ticket_field, 'field_value')
      end
    end

    context 'when ticket field is a custom checkbox' do
      it 'calls check_box_value' do
        ticket_field = double('TicketField', field_type: 'custom_checkbox', selectable_fields?: false, all_lookup_field?: false)
        allow(helper).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(helper).to receive(:check_box_value).with('field_value')
        helper.custom_ticket_field_value(ticket_field, 'field_value')
      end
    end

    context 'when ticket field is of other types' do
      it 'returns the field value as string' do
        ticket_field = double('TicketField', field_type: 'custom_text', selectable_fields?: false, all_lookup_field?: false)
        allow(helper).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(helper.custom_ticket_field_value(ticket_field, 'field_value')).to eq('field_value')
      end

      it 'returns an empty string if field value is nil' do
        ticket_field = double('TicketField', field_type: 'custom_text', selectable_fields?: false, all_lookup_field?: false)
        allow(helper).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(helper.custom_ticket_field_value(ticket_field, nil)).to eq(nil)
      end
    end

    context 'when ticket field type is not handled explicitly' do
      it 'returns nil for an unknown field type' do
        ticket_field = double('TicketField', field_type: 'unknown_type', selectable_fields?: false, all_lookup_field?: false)
        allow(helper).to receive(:get_ticket_field).with('field_name').and_return(ticket_field)
        expect(helper.custom_ticket_field_value(ticket_field, 'field_value')).to be_nil
      end
    end
  end

  describe '#check_box_value' do
    context 'when field value is true' do
      it 'returns "Checked"' do
        expect(helper.check_box_value(true)).to eq('True')
      end
    end

    context 'when field value is false' do
      it 'returns "Unchecked"' do
        expect(helper.check_box_value(false)).to eq('False')
      end
    end

    context 'when field value is nil' do
      it 'returns "Unchecked"' do
        expect(helper.check_box_value(nil)).to eq('False')
      end
    end
  end
end
