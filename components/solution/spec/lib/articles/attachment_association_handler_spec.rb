# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Articles::AttachmentAssociationHandler, type: :unit do
  let(:attachment_record) { Helpdesk::Attachment.create!(content_file_size: 5.megabytes) }
  let(:big_attachment)    { Helpdesk::Attachment.create!(content_file_size: 50.megabytes) }
  let(:cloud_files)       { [] }
  let(:attachments_proxy) { [] }
  let(:item) do
    double(
      'Article',
      current_version: double('Version', attachments: [attachment_record]),
      attachments: attachments_proxy
    )
  end

  describe '#valid?' do
    context 'when private api' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'allows the attachment when size is within limit' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record.id], cloud_files: cloud_files)
        expect(handler.valid?).to be true
      end

      it "doesn't allow the attachment when size exceeds the limit" do
        allow(Account.current.attachments).to receive(:where).and_return([big_attachment])
        handler = described_class.new(item: item, attachments: [big_attachment.id], cloud_files: cloud_files)
        expect(handler.valid?).to be false
      end
    end

    context 'when public api' do
      before { allow(Current).to receive(:private_api?).and_return(false) }

      let(:attachment_stub) { double('Attachment', size: 5.megabytes) }
      let(:big_attachment_stub) { double('Attachment', size: 50.megabytes) }

      it 'allows the attachment when combined size is within limit' do
        handler = described_class.new(item: item, attachments: [attachment_stub], cloud_files: cloud_files)
        allow(handler).to receive(:build_normal_attachments) do |article, _|
          article.attachments << attachment_stub
        end
        expect(handler.valid?).to be true
      end

      it "doesn't allow the attachment when combined size exceeds the limit" do
        handler = described_class.new(item: item, attachments: [big_attachment_stub], cloud_files: cloud_files)
        allow(handler).to receive(:build_normal_attachments) do |article, _|
          article.attachments << big_attachment_stub
        end
        expect(handler.valid?).to be false
      end

      it 'does not call attachment_builder for public API' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record], cloud_files: cloud_files)
        allow(handler).to receive(:build_normal_attachments)
        expect(handler).not_to receive(:attachment_builder)
        handler.call
      end

      it 'calls build_normal_attachments for public API' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record], cloud_files: cloud_files)
        expect(handler).to receive(:build_normal_attachments)
        handler.call
      end
    end
  end

  describe '#call' do
    context 'when private api' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'associates attachments to the item' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record.id], cloud_files: cloud_files)
        allow(handler).to receive(:attachment_builder) do |_, proxy, _|
          proxy << attachment_record
        end
        expect { handler.call }.to change { attachments_proxy.size }.by(1)
        expect(attachments_proxy).to include(attachment_record)
      end

      it 'calls attachment_builder for private API' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record.id], cloud_files: cloud_files)
        allow(handler).to receive(:attachment_builder)
        handler.call
        expect(handler).to have_received(:attachment_builder).with(item, attachments_proxy, cloud_files)
      end
    end

    context 'when public api' do
      before { allow(Current).to receive(:private_api?).and_return(false) }

      it 'calls build_normal_attachments for public API' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(item: item, attachments: [attachment_record], cloud_files: cloud_files)
        expect(handler).to receive(:build_normal_attachments)
        handler.call
      end
    end
  end

  describe '#params_attachment_size' do
    it 'returns the sum of attachment sizes when attachments are present' do
      handler = described_class.new(item: item, attachments: [], cloud_files: cloud_files)
      handler.instance_variable_set(:@attachments, [double(size: 5), double(size: 10)])
      expect(handler.send(:params_attachment_size)).to eq(15)
    end

    it 'returns 0 when attachments are nil' do
      handler = described_class.new(item: item, attachments: [], cloud_files: cloud_files)
      handler.instance_variable_set(:@attachments, nil)
      expect(handler.send(:params_attachment_size)).to eq(0)
    end
  end

  describe '#current_version_attachments_size' do
    context 'when current_version has attachments' do
      it 'returns the sum of current version attachments sizes' do
        item = double(
          'Article',
          current_version: double('Version', attachments: [
            double(content_file_size: 5),
            double(content_file_size: 10)
          ])
        )
        handler = described_class.new(item: item, attachments: [], cloud_files: [])
        expect(handler.send(:current_version_attachments_size)).to eq(15)
      end
    end

    context 'when current_version is nil' do
      it 'returns 0' do
        item = double('Article', current_version: nil)
        handler = described_class.new(item: item, attachments: [], cloud_files: [])
        expect(handler.send(:current_version_attachments_size)).to eq(0)
      end
    end

    context 'when attachments is nil' do
      it 'returns 0' do
        item = double('Article', current_version: double('Version', attachments: nil))
        handler = described_class.new(item: item, attachments: [], cloud_files: [])
        expect(handler.send(:current_version_attachments_size)).to eq(0)
      end
    end
  end
end
