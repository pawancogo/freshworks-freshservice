# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::NestedTicketField, type: :model do
  let(:default_nested_ticket_field) { described_class.new(name: 'test_field_name') }
  let(:custom_nested_ticket_field) { described_class.new(name: 'test_field_name_1') }

  describe '#tfs_field_name' do
    context 'when called for default field' do
      it 'returns the name of the field without account id' do
        allow_any_instance_of(described_class).to receive(:default?).and_return(true)
        expect(default_nested_ticket_field.tfs_field_name).to eq('test_field_name')
      end
    end

    context 'when called for custom field' do
      it 'returns the name of the field without account id' do
        allow_any_instance_of(described_class).to receive(:default?).and_return(false)
        expect(custom_nested_ticket_field.tfs_field_name).to eq('test_field_name')
      end
    end
  end

  it 'should split the label of the nestedfield' do
    nestedfield = described_class.new(label: '    label   test   ', label_in_portal: '  label  in portal  test  ', name: 'label test')
    allow_any_instance_of(described_class).to receive(:check_field_limit).and_return(true)
    nestedfield.validate!
    expect(nestedfield.label).to eq('label   test')
    expect(nestedfield.label_in_portal).to eq('label  in portal  test')
  end
end
