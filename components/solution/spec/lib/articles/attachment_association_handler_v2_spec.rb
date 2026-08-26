# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Articles::AttachmentAssociationHandlerV2, type: :unit do
  include SolutionsHelper

  let(:account) { Account.current }
  let(:agent) { add_test_agent(account) }
  let(:article) { double('Article', attachments: []) }
  let(:params) { { article: article, attachments: [], cloud_attachments: [] } }

  before do
    account.make_current
    agent.make_current
  end

  describe '#initialize' do
    it 'accepts params hash' do
      handler = described_class.new(params: params)
      expect(handler).to be_a(Articles::AttachmentAssociationHandlerV2)
    end
  end

  describe 'delegation to handlers' do
    context 'when private API' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'instantiates PrivateAttachmentHandler with correct params' do
        expect(Articles::PrivateAttachmentHandler).to receive(:new).with(params: params).and_return(
          instance_double(Articles::PrivateAttachmentHandler, valid?: true)
        )
        handler = described_class.new(params: params)
        handler.valid?
      end

      it 'delegates #valid? to PrivateAttachmentHandler' do
        private_handler = instance_double(Articles::PrivateAttachmentHandler)
        allow(Articles::PrivateAttachmentHandler).to receive(:new).and_return(private_handler)
        allow(private_handler).to receive(:valid?).and_return(true)
        handler = described_class.new(params: params)
        expect(handler.valid?).to be true
        expect(private_handler).to have_received(:valid?)
      end

      it 'delegates #call to PrivateAttachmentHandler' do
        private_handler = instance_double(Articles::PrivateAttachmentHandler)
        allow(Articles::PrivateAttachmentHandler).to receive(:new).and_return(private_handler)
        allow(private_handler).to receive(:call)
        handler = described_class.new(params: params)
        handler.call
        expect(private_handler).to have_received(:call)
      end
    end

    context 'when public API' do
      before { allow(Current).to receive(:private_api?).and_return(false) }
      it 'instantiates PublicAttachmentHandler with correct params' do
        expect(Articles::PublicAttachmentHandler).to receive(:new).with(params: params).and_return(
          instance_double(Articles::PublicAttachmentHandler, valid?: true)
        )
        handler = described_class.new(params: params)
        handler.valid?
      end

      it 'delegates #valid? to PublicAttachmentHandler' do
        public_handler = instance_double(Articles::PublicAttachmentHandler)
        allow(Articles::PublicAttachmentHandler).to receive(:new).and_return(public_handler)
        allow(public_handler).to receive(:valid?).and_return(true)
        handler = described_class.new(params: params)
        expect(handler.valid?).to be true
        expect(public_handler).to have_received(:valid?)
      end

      it 'delegates #call to PublicAttachmentHandler' do
        public_handler = instance_double(Articles::PublicAttachmentHandler)
        allow(Articles::PublicAttachmentHandler).to receive(:new).and_return(public_handler)
        allow(public_handler).to receive(:call)
        handler = described_class.new(params: params)
        handler.call
        expect(public_handler).to have_received(:call)
      end
    end

    context 'when Current.private_api? is nil' do
      before { allow(Current).to receive(:private_api?).and_return(nil) }
      it 'defaults to private API handler' do
        private_handler = instance_double(Articles::PrivateAttachmentHandler)
        allow(Articles::PrivateAttachmentHandler).to receive(:new).and_return(private_handler)
        allow(private_handler).to receive(:valid?).and_return(true)
        handler = described_class.new(params: params)
        expect(handler.valid?).to be true
      end
    end
  end

  describe 'handler memoization' do
    it 'creates handler only once' do
      allow(Current).to receive(:private_api?).and_return(true)
      expect(Articles::PrivateAttachmentHandler).to receive(:new).once.and_return(
        instance_double(Articles::PrivateAttachmentHandler, valid?: true, call: nil)
      )
      handler = described_class.new(params: params)
      handler.valid?
      handler.call
    end
  end
end
