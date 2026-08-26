# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ESignature::RequestArgsValidation, type: :validator do
  let(:base_params) do
    {
      attachment_id: 1,
      template_id: 1,
      email_meta: {
        title: 'Test Document',
        subject: 'Please sign this document',
        message: 'Here is the document for your signature'
      },
      requester_note_meta: {
        body: 'Note body',
        from_email: 'requester@example.com'
      },
      action: 'create'
    }
  end

  let(:signer1_name) { Faker::Name.name }
  let(:signer2_name) { Faker::Name.name }
  let(:signer3_name) { Faker::Name.name }
  let(:signer4_name) { Faker::Name.name }
  let(:signer1_email) { Faker::Internet.email }
  let(:signer2_email) { Faker::Internet.email }
  let(:signer3_email) { Faker::Internet.email }
  let(:signer4_email) { Faker::Internet.email }
  # Distinct by construction; Faker::Lorem.word can collide and merge unrelated signatures by label.
  let(:label1) { 'e_sig_recipient_label_one' }
  let(:label2) { 'e_sig_recipient_label_two' }

  describe '#validate_email_uniqueness' do
    context 'when action is create' do
      context 'valid scenarios - label is present' do
        it 'should return valid when a single signature is present' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid only if the email address is unique for each signature' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer2_name, email_address: signer2_email, order: 1, label: label2 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid only if the same email address is used across all the signature clones' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid when same email address is used across all the signature clones, but unique across different signatures' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer2_name, email_address: signer2_email, order: 1, label: label2 },
              { name: signer2_name, email_address: signer2_email, order: 1, label: label2 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end
      end

      context 'valid scenarios - label is not present' do
        it 'should return valid when a single signature is present' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid only if the email address is unique for each signature' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer2_name, email_address: signer2_email, order: 1, label: label2 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid only if the same email address is used across all the signature clones' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer1_name, email_address: signer1_email, order: 0 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid when same email address is used across all the signature clones, but unique across different signatures' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer2_name, email_address: signer2_email, order: 1 },
              { name: signer2_name, email_address: signer2_email, order: 1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end

        it 'should return valid when same email address is used across all the signature clones, but unique across different signatures when label is present for few signs' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer2_name, email_address: signer2_email, order: 1 },
              { name: signer2_name, email_address: signer2_email, order: 1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).to be_valid
        end
      end

      context 'invalid scenarios - label is present' do
        it 'should return invalid if the different email addresses are sent for the signature clones' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer3_name, email_address: signer3_email, order: 0, label: label1 },
              { name: signer2_name, email_address: signer2_email, order: 1, label: label2 },
              { name: signer4_name, email_address: signer4_email, order: 1, label: label2 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).not_to be_valid
          expect(validator.errors[:signature_requests]).to be_present
          expect(validator.errors[:signature_requests].first).to eq('Cloned signatures must use the same email address')
        end

        it 'should return invalid if the same email address is used across different signatures' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
              { name: signer2_name, email_address: signer1_email, order: 1, label: label2 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).not_to be_valid
          expect(validator.errors[:signature_requests]).to be_present
          expect(validator.errors[:signature_requests].first).to include(signer1_email)
        end
      end

      context 'invalid scenarios - label is not present' do
        it 'should return invalid if the different email addresses are sent for the signature clones' do
          params = base_params.merge(
            signature_meta: [
              { name: signer1_name, email_address: signer1_email, order: 0 },
              { name: signer1_name, email_address: signer3_email, order: 0 },
              { name: signer2_name, email_address: signer2_email, order: 1 },
              { name: signer2_name, email_address: signer4_email, order: 1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).not_to be_valid
          expect(validator.errors[:signature_requests]).to be_present
          expect(validator.errors[:signature_requests].first).to eq('Cloned signatures must use the same email address')
        end

        it 'should return invalid if the same email address is used across different signatures' do
          params = base_params.merge(
            signature_meta: [
                { name: signer1_name, email_address: signer1_email, order: 0 },
                { name: signer2_name, email_address: signer1_email, order: 1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).not_to be_valid
          expect(validator.errors[:signature_requests]).to be_present
          expect(validator.errors[:signature_requests].first).to include(signer1_email)
        end

        it 'should return invalid if the same email address is used across different signatures' do
          params = base_params.merge(
            signature_meta: [
                { name: signer1_name, email_address: signer1_email, order: 0, label: label1 },
                { name: signer2_name, email_address: signer1_email, order: 1 }
            ]
          )
          validator = described_class.new(params)
          allow(validator).to receive(:validate_signature_limit).and_return(true)
          expect(validator).not_to be_valid
          expect(validator.errors[:signature_requests]).to be_present
          expect(validator.errors[:signature_requests].first).to include(signer1_email)
        end
      end
    end
  end
end
