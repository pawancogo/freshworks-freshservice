# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Itil::ItTaskForm, type: :model do
  describe '#attachment_fields' do
    let(:form) { described_class.new }

    context 'when form has attachment fields' do
      it 'returns only attachment fields' do
        attachment_field = double('field', attachment_field?: true)
        text_field = double('field', attachment_field?: false)
        allow(form).to receive(:flat_fields).and_return([attachment_field, text_field])

        result = form.attachment_fields
        expect(result).to contain_exactly(attachment_field)
      end
    end

    context 'when form has no attachment fields' do
      it 'returns empty array' do
        text_field = double('field', attachment_field?: false)
        allow(form).to receive(:flat_fields).and_return([text_field])

        result = form.attachment_fields
        expect(result).to be_empty
      end
    end

    context 'when form has no fields' do
      it 'returns empty array' do
        allow(form).to receive(:flat_fields).and_return([])

        result = form.attachment_fields
        expect(result).to be_empty
      end
    end
  end

  describe '#existing_attachment_fields' do
    let(:form) { described_class.new }

    context 'when form has attachment fields with column names' do
      it 'returns hash of column_name to field_id' do
        attachment_field = double('field',
                                   id: 1,
                                   attachment_field?: true,
                                   column_name: 'attachment_tf_01')
        text_field = double('field',
                            id: 2,
                            attachment_field?: false,
                            column_name: 'text_01')
        allow(form).to receive(:flat_fields).and_return([attachment_field, text_field])

        result = form.existing_attachment_fields
        expect(result).to eq({ 'attachment_tf_01' => 1 })
      end
    end

    context 'when attachment field has nil column_name' do
      it 'excludes fields with nil column_name' do
        attachment_field = double('field',
                                   id: 1,
                                   attachment_field?: true,
                                   column_name: nil)
        allow(form).to receive(:flat_fields).and_return([attachment_field])

        result = form.existing_attachment_fields
        expect(result).to be_empty
      end
    end

    context 'when form has no attachment fields' do
      it 'returns empty hash' do
        text_field = double('field',
                            id: 1,
                            attachment_field?: false,
                            column_name: 'text_01')
        allow(form).to receive(:flat_fields).and_return([text_field])

        result = form.existing_attachment_fields
        expect(result).to be_empty
      end
    end

    context 'when form has multiple attachment fields' do
      it 'returns all attachment fields in hash' do
        attachment_field1 = double('field',
                                    id: 1,
                                    attachment_field?: true,
                                    column_name: 'attachment_tf_01')
        attachment_field2 = double('field',
                                    id: 2,
                                    attachment_field?: true,
                                    column_name: 'attachment_tf_02')
        allow(form).to receive(:flat_fields).and_return([attachment_field1, attachment_field2])

        result = form.existing_attachment_fields
        expect(result).to eq({
          'attachment_tf_01' => 1,
          'attachment_tf_02' => 2
        })
      end
    end
  end
end
