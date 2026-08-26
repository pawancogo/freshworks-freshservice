# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::Attachment::ModelMethods, type: :model do
  let(:test_class) do
    Class.new do
      include FormService::Attachment::ModelMethods

      attr_accessor :field_attachments

      def initialize
        @field_attachments = []
      end
    end
  end

  let(:test_instance) { test_class.new }

  describe '#deassociate_attachments' do
    let(:ids) { [1] }

    context 'when grouped attachments have blank parent_type (line 66 then branch)' do
      it 'skips updating field_attachments_central_changes for blank column_name' do
        attachment_with_blank_parent = double('attachment', parent_type: nil)
        relation = double('relation')
        allow(relation).to receive(:group_by).and_return({ nil => [attachment_with_blank_parent] })
        allow(relation).to receive(:destroy_all)

        allow(Account).to receive(:current).and_return(double(attachments: double(where: relation)))

        test_instance.send(:deassociate_attachments, ids)

        expect(test_instance.field_attachments_central_changes).to eq({})
      end
    end

    context 'when grouped attachments have present parent_type' do
      it 'sets field_attachments_central_changes for that column_name' do
        attachment_with_parent = double('attachment', parent_type: 'documents')
        relation = double('relation')
        allow(relation).to receive(:group_by).and_return({ 'documents' => [attachment_with_parent] })
        allow(relation).to receive(:destroy_all)

        allow(Account).to receive(:current).and_return(double(attachments: double(where: relation)))

        test_instance.send(:deassociate_attachments, ids)

        expect(test_instance.field_attachments_central_changes).to eq({ 'documents' => {} })
      end
    end
  end
end
