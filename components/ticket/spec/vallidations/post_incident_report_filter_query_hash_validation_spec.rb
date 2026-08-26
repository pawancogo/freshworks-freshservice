# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Ticket::PostIncidentReportFilterQueryHashValidation, type: :unit do
  subject { described_class.new(params) }

  let(:params) do
    {
      condition: 'state',
      type: 'default',
      operator: 'is_in',
      value: [rand(1..2).to_s]  # Updated to use only draft (1) and published (2)
    }
  end

  describe '#validate :condition' do
    context 'when condition is valid' do
      it { is_expected.to be_valid }
    end

    context 'when condition is invalid' do
      before { params[:condition] = Faker::Name.name }
      it { is_expected.not_to be_valid }
    end

    context 'when condition is empty' do
      before { params[:condition] = nil }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :type' do
    context 'when type is valid' do
      it { is_expected.to be_valid }
    end

    context 'when type is invalid' do
      before { params[:type] = Faker::Name.name }
      it { is_expected.not_to be_valid }
    end

    context 'when type is empty' do
      before { params[:type] = nil }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :operator' do
    context 'when operator is valid' do
      it { is_expected.to be_valid }
    end

    context 'when operator is invalid' do
      before { params[:operator] = Faker::Name.name }
      it { is_expected.not_to be_valid }
    end

    context 'when operator is empty' do
      before { params[:operator] = nil }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :value' do
    context 'when value is valid' do
      it { is_expected.to be_valid }
    end

    context 'when value is invalid' do
      before { params[:value] = [Faker::Number.number(digits: 2).to_i] }
      it { is_expected.not_to be_valid }
    end

    context 'when value is empty' do
      before { params[:value] = [] }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :validate_state' do
    before { params[:condition] = 'state' }

    context 'when state values are valid' do
      context 'with single valid state' do
        before { params[:value] = ['1'] }
        it { is_expected.to be_valid }
      end

      context 'with multiple valid states' do
        before { params[:value] = %w[1 2] }
        it { is_expected.to be_valid }
      end

      context 'with all available states for feature flag enabled' do
        before do
          params[:value] = %w[1 2] # draft: 1, published: 2
        end
        it { is_expected.to be_valid }
      end
    end

    context 'when state values are invalid' do
      context 'with invalid state id' do
        before { params[:value] = ['99'] }
        it { is_expected.not_to be_valid }
      end

      context 'with mix of valid and invalid state ids' do
        before { params[:value] = %w[1 99] }
        it { is_expected.not_to be_valid }
      end
    end
  end

  describe '#validate :validate_approval_status' do
    before do
      params[:condition] = 'approval_status'
      # Mock the filtering fields to include approval_status
      allow(Ticket::PostIncidentReport::FilterConstants).to receive(:pir_default_filtering_fields).and_return(%w[state workspace_id created_at impacted_services updated_by approval_status])
    end

    context 'when approval status values are valid' do
      context 'with single valid approval status' do
        before { params[:value] = ['0'] } # requested
        it { is_expected.to be_valid }
      end

      context 'with multiple valid approval statuses' do
        before { params[:value] = %w[0 1 2] } # requested, approved, rejected
        it { is_expected.to be_valid }
      end

      context 'with all valid approval statuses' do
        before { params[:value] = %w[0 1 2 3 4] } # all valid statuses
        it { is_expected.to be_valid }
      end
    end

    context 'when approval status values are invalid' do
      context 'with invalid approval status id' do
        before { params[:value] = ['99'] }
        it { is_expected.not_to be_valid }
      end

      context 'with mix of valid and invalid approval status ids' do
        before { params[:value] = %w[1 99] }
        it { is_expected.not_to be_valid }
      end

      context 'with negative approval status id' do
        before { params[:value] = ['-1'] }
        it { is_expected.not_to be_valid }
      end
    end
  end

  describe '#validate :validate_date_field_value' do
    before do
      params[:condition] = 'created_at'
      params[:operator] = 'is_greater_than'
    end

    context 'when validate_date_field_value is valid' do
      before { params[:value] = { 'from' => DateTime.now.utc.iso8601, 'to' => (DateTime.now + 1.day).utc.iso8601 } }
      it { is_expected.to be_valid }
    end

    context 'when validate_date_field_value is invalid' do
      before { params[:value] = { 'from' => nil, 'to' => nil } }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :valid_condition_key' do
    context 'when valid_condition_key is valid' do
      it { is_expected.to be_valid }
    end

    context 'when valid_condition_key is invalid' do
      before { params[:condition] = Faker::Name.name }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :validate_search_value_limit' do
    before do
      params[:condition] = 'impacted_services'
    end

    context 'when validate_search_value_limit is valid' do
      before { params[:value] = 10.times.map { { 'id' => Faker::Number.number(digits: 1), 'name' => Faker::Name.name } } }
      it { is_expected.to be_valid }
    end

    context 'when validate_search_value_limit is invalid' do
      before { params[:value] = 30.times.map { { 'id' => Faker::Number.number(digits: 1), 'name' => Faker::Name.name } } }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :validate_search_fld_value' do
    before do
      params[:condition] = 'impacted_services'
    end

    context 'when validate_search_fld_value is valid' do
      before { params[:value] = 10.times.map { { 'id' => Faker::Number.number(digits: 1), 'name' => Faker::Name.name } } }
      it { is_expected.to be_valid }
    end

    context 'when validate_search_fld_value is invalid' do
      before { params[:value] = 5.times.map { { 'key' => Faker::Number.number(digits: 1), 'name' => Faker::Name.name } } }
      it { is_expected.not_to be_valid }
    end
  end
end
