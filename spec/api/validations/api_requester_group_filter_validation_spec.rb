# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiRequesterGroupFilterValidation do
  subject { described_class.new(params, nil, true) }

  shared_examples 'order validation' do
    context 'when order_by is not string' do
      let(:params) { { order_by: Faker::Number.number(digits: 10).to_i } }

      it 'returns invalid' do
        expect(subject).to be_invalid
        expect(subject.errors).to be_of_kind(:order_by, :datatype_mismatch)
      end
    end

    context 'when order_by is not included in permitted values' do
      let(:params) { { order_by: Faker::Lorem.word } }

      it 'returns invalid' do
        expect(subject).to be_invalid
        expect(subject.errors).to be_of_kind(:order_by, :not_included)
      end
    end

    context 'when order_by is included in permitted values' do
      let(:params) { { order_by: 'name' } }

      it 'returns valid' do
        expect(subject).to be_valid
      end
    end

    context 'when order_type is not included in permitted values' do
      let(:params) { { order_type: Faker::Lorem.word } }

      it 'returns invalid' do
        expect(subject).to be_invalid
        expect(subject.errors).to be_of_kind(:order_type, :not_included)
      end
    end

    context 'when order_type is included in permitted values' do
      let(:params) { { order_type: 'asc' } }

      it 'returns valid' do
        expect(subject).to be_valid
      end
    end
  end

  shared_examples 'workspace_id validation' do
    context 'when workspace_id param is given' do
      context 'when it is not an integer' do
        let(:params) { { workspace_id: Faker::Lorem.word } }

        it 'returns invalid' do
          expect(subject).to be_invalid
          expect(subject.errors).to be_of_kind(:workspace_id, :datatype_mismatch)
        end
      end

      context 'when it is not a valid workspace_id' do
        let(:params) { { workspace_id: Faker::Number.number(digits: 10).to_i } }

        it 'returns invalid' do
          expect(subject).to be_invalid
          expect(subject.errors).to be_of_kind(:workspace_id, :invalid)
        end
      end

      context 'when it contains only valid workspace_id' do
        let(:params) { { workspace_id: workspace.display_id } }

        it 'returns valid' do
          expect(subject).to be_valid
        end
      end
    end
  end

  shared_examples 'workspace_ids validation' do
    context 'when workspace_ids param is given' do
      context 'when it is not an integer' do
        let(:params) { { workspace_ids: [Faker::Lorem.word] } }

        it 'returns invalid' do
          expect(subject).to be_invalid
          expect(subject.errors).to be_of_kind(:workspace_ids, :datatype_mismatch)
        end
      end

      context 'when it is not a valid workspace_id' do
        let(:params) { { workspace_ids: [Faker::Number.number(digits: 10).to_i] } }

        it 'returns invalid' do
          expect(subject).to be_invalid
          expect(subject.errors).to be_of_kind(:workspace_ids, :invalid)
        end
      end

      context 'when it contains only valid workspace_id' do
        let(:params) { { workspace_ids: [workspace.display_id] } }

        it 'returns valid' do
          expect(subject).to be_valid
        end
      end
    end
  end

  context 'when account mode is ITSM' do
    let(:workspace) { Account.current.global_workspace_from_cache }

    include_examples 'order validation'
    include_examples 'workspace_id validation'
    include_examples 'workspace_ids validation'
  end

  context 'when account mode is MSP', account_mode: :msp do
    let(:workspace) { Workspace.primary_workspace }

    include_examples 'order validation'
    include_examples 'workspace_id validation'
    include_examples 'workspace_ids validation'
  end
end
