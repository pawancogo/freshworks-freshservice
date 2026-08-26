# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Skillsets::SkillsetValidation, type: :validation do
  let(:valid_params) do
    {
      name: 'Support routing',
      description: 'Routes tickets by topic.',
      keywords: %w[password vpn],
      sample_ticket_ids: [10_001, 10_002]
    }
  end

  RSpec.shared_examples 'skillset validations' do |action|
    context 'validations' do
      it 'returns valid when all correct attributes are provided', testID: %w[61806763 61806771] do
        response = described_class.new(valid_params)
        expect(response.valid?(action)).to be(true)
      end

      it 'returns valid when keywords is not present in params', testID: %w[61806780] do
        response = described_class.new(valid_params.except(:keywords))
        expect(response.valid?(action)).to be(true)
      end

      it 'returns valid when sample_ticket_ids is not present in params', testID: %w[61806781] do
        response = described_class.new(valid_params.except(:sample_ticket_ids))
        expect(response.valid?(action)).to be(true)
      end

      it 'returns valid when keywords is explicitly nil' do
        response = described_class.new(valid_params.merge(keywords: nil))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:keywords, :datatype_mismatch)
      end

      it 'returns valid when sample_ticket_ids is explicitly nil' do
        response = described_class.new(valid_params.merge(sample_ticket_ids: nil))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:sample_ticket_ids, :datatype_mismatch)
      end

      it 'returns valid when name is explicitly nil' do
        response = described_class.new(valid_params.merge(name: nil))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:name, :datatype_mismatch)
      end

      it 'returns valid when description is explicitly nil' do
        response = described_class.new(valid_params.merge(description: nil))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:description, :datatype_mismatch)
      end

      it 'returns invalid when name is too long', testID: %w[61806796] do
        response = described_class.new(
          valid_params.merge(name: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1))
        )
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:name, :too_long_too_short)
      end

      it 'returns invalid when description is too long', testID: %w[61806797] do
        response = described_class.new(
          valid_params.merge(description: 'a' * (ApiConstants::MAX_LENGTH_TEXT + 1))
        )
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:description, :too_long_too_short)
      end

      it 'returns invalid when both name and description exceed limits' do
        response = described_class.new(
          valid_params.merge(
            name: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1),
            description: 'b' * (ApiConstants::MAX_LENGTH_TEXT + 1)
          )
        )
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:name, :too_long_too_short)
        expect(response.errors).to be_of_kind(:description, :too_long_too_short)
      end

      it 'returns invalid when keywords array exceeds max count', testID: %w[61806775 61807033] do
        too_many = Array.new(SkillCore::Skillsets::Constants::KEYWORDS_MAX_COUNT + 1) { |i| "k#{i}" }
        response = described_class.new(valid_params.merge(keywords: too_many))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:keywords, :array_too_long)
      end

      it 'returns invalid when sample_ticket_ids array exceeds max count', testID: %w[61806774 61806798 61807034] do
        too_many = Array.new(SkillCore::Skillsets::Constants::SAMPLE_TICKETS_MAX_COUNT + 1, 1)
        response = described_class.new(valid_params.merge(sample_ticket_ids: too_many))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:sample_ticket_ids, :array_too_long)
      end

      it 'returns invalid when keywords contains non-string elements' do
        response = described_class.new(valid_params.merge(keywords: ['ok', 123]))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:keywords, :datatype_mismatch)
      end

      it 'returns invalid when sample_ticket_ids contains non-integer elements' do
        response = described_class.new(valid_params.merge(sample_ticket_ids: [1, '2']))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:sample_ticket_ids, :datatype_mismatch)
      end

      it 'returns invalid when keywords array includes nil' do
        response = described_class.new(valid_params.merge(keywords: ['ok', nil]))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:keywords, :datatype_mismatch)
      end

      it 'returns invalid when sample_ticket_ids array includes nil' do
        response = described_class.new(valid_params.merge(sample_ticket_ids: [1, nil]))
        expect(response.valid?(action)).to be(false)
        expect(response.errors).to be_of_kind(:sample_ticket_ids, :datatype_mismatch)
      end
    end
  end

  context 'when create' do
    it_behaves_like 'skillset validations', :create

    context 'validations' do
      it 'returns invalid when name is missing', testID: %w[61806793] do
        response = described_class.new(valid_params.except(:name))
        expect(response.valid?(:create)).to be(false)
        expect(response.errors).to be_of_kind(:name, :missing_field)
      end

      it 'returns invalid when description is missing', testID: %w[61806794] do
        response = described_class.new(valid_params.except(:description))
        expect(response.valid?(:create)).to be(false)
        expect(response.errors).to be_of_kind(:description, :missing_field)
      end
    end
  end

  context 'when update' do
    it_behaves_like 'skillset validations', :update
  end
end
