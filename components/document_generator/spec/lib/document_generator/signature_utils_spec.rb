# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::SignatureUtils do
  include DocumentGeneratorHelper

  let(:document_template) { instance_double('DocumentTemplate', configs: { 'signature_info' => signature_info }) }
  let(:document) { instance_double('Catalog::RequestedDocument', document_template: document_template) }

  describe '.build_signature_meta' do
    context 'when signature info is present' do
      let(:signature_info) do
        [
          { 'order' => 1, 'x' => 100, 'y' => 200 },
          { 'order' => 2, 'x' => 300, 'y' => 400 }
        ]
      end

      let(:meta) do
        [
          { 'order' => 1, 'name' => 'Alice', 'email_address' => 'alice@example.com' },
          { 'order' => 2, 'name' => 'Bob', 'email_address' => 'bob@example.com' }
        ]
      end

      it 'returns merged signature details with signer info' do
        result = described_class.build_signature_meta(document, meta)

        expect(result).to eq([
          { 'order' => 1, 'x' => 100, 'y' => 200, signer: { name: 'Alice', email: 'alice@example.com' } },
          { 'order' => 2, 'x' => 300, 'y' => 400, signer: { name: 'Bob', email: 'bob@example.com' } }
        ])
      end

      it 'returns nil' do
        result = described_class.build_signature_meta(document, meta)

        expect(result).to eq([
          { 'order' => 1, 'x' => 100, 'y' => 200, signer: { name: 'Alice', email: 'alice@example.com' } },
          { 'order' => 2, 'x' => 300, 'y' => 400, signer: { name: 'Bob', email: 'bob@example.com' } }
        ])
      end
    end

    context 'when signature info is absent' do
      let(:signature_info) { [] }
      let(:meta) { [] }

      it 'returns nil' do
        result = described_class.build_signature_meta(document, meta)

        expect(result).to eq(nil)
      end
    end

    context 'when signature info is present and label is present' do
      let(:signature_info) do
        [
          { 'name' => 'sign1', 'order' => 1, 'x' => 100, 'y' => 200 },
          { 'name' => 'sign2', 'order' => 2, 'x' => 300, 'y' => 400 }
        ]
      end

      let(:meta) do
        [
          { 'label' => 'sign1', 'order' => 1, 'name' => 'Alice', 'email_address' => 'alice@example.com' },
          { 'label' => 'sign2', 'order' => 2, 'name' => 'Bob', 'email_address' => 'bob@example.com' },
          { 'label' => 'sign3', 'order' => 3, 'name' => 'Charlie', 'email_address' => 'charlie@example.com' }
        ]
      end

      it 'returns merged signature details with signer info' do
        result = described_class.build_signature_meta(document, meta)
        expect(result).to eq([
          { 'name' => 'sign1', 'order' => 1, 'x' => 100, 'y' => 200, signer: { name: 'Alice', email: 'alice@example.com' } },
          { 'name' => 'sign2', 'order' => 2, 'x' => 300, 'y' => 400, signer: { name: 'Bob', email: 'bob@example.com' } }
        ])
      end
    end

    context 'when signature info is present and label is not present' do
      let(:signature_info) do
        [
          { 'name' => 'sign1', 'order' => 1, 'x' => 100, 'y' => 200 },
          { 'name' => 'sign2', 'order' => 2, 'x' => 300, 'y' => 400 }
        ]
      end

      let(:meta) do
        [
          { 'order' => 1, 'name' => 'Alice', 'email_address' => 'alice@example.com' },
          { 'order' => 2, 'name' => 'Bob', 'email_address' => 'bob@example.com' }
        ]
      end

      it 'returns merged signature details with signer info' do
        result = described_class.build_signature_meta(document, meta)
        expect(result).to eq([
          { 'name' => 'sign1', 'order' => 1, 'x' => 100, 'y' => 200, signer: { name: 'Alice', email: 'alice@example.com' } },
          { 'name' => 'sign2', 'order' => 2, 'x' => 300, 'y' => 400, signer: { name: 'Bob', email: 'bob@example.com' } }
        ])
      end
    end
  end
end
