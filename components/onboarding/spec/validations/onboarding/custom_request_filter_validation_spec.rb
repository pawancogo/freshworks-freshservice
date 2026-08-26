# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Onboarding::CustomRequestFilterValidation do
  before do
    @account.reload
    @agent.make_current
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
  end

  let(:request_params) do
    {
      'name' => 'Onboarding Request Test Filter',
      'order_by' => 'created_at',
      'order_type' => 'desc',
      'visibility' => 3,
      'query_hash' => '[]',
      'module_type' => 'Onboarding',
      'email' => @agent.email,
      'status' => FormService::EmpOnboardingConstants::STATUS[:in_progress]
    }.with_indifferent_access
  end

  describe '#valid?' do
    context 'when validation is valid' do
      it 'valid request' do
        request_filter = Onboarding::CustomRequestFilterValidation.new(request_params)
        expect(request_filter.valid?(:index)).to be_truthy
      end

      it 'valid request with default filter' do
        spec_params = request_params.merge(
          {
            query_hash: [
              { condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }
            ],
            'filter' => 'all'
          }
        )
        request_filter = Onboarding::CustomRequestFilterValidation.new(spec_params)
        expect(request_filter.valid?(:index)).to be_truthy
      end

      it 'valid request with custom filter' do
        custom_onboarding_request_filter = OpenStruct.new(id: 2024)
        allow(Account.current)
          .to(receive(:custom_onboarding_request_filters))
          .and_return([custom_onboarding_request_filter])
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.merge(
            {
              query_hash: [
                { condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }
              ],
              'filter' => '2024'
            }
          )
        )
        expect(request_filter.valid?(:index)).to be_truthy
      end

      it 'valid include with item and without status' do
        item = OpenStruct.new
        allow(item).to(receive(:attributes).and_return({}))
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.except('status').merge('include' => 'requester'),
          item
        )
        expect(request_filter.valid?(:index)).to be_truthy
      end

      it 'valid when blank space is passed in include' do
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.merge('include' => '')
        )
        expect(request_filter.valid?(:index)).to be_truthy
      end
    end

    context 'when validation is invalid' do
      it 'invalid include' do
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.merge('include' => 'agents')
        )
        expect(request_filter.valid?(:index)).to be_falsey
      end

      it 'invalid filter' do
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.merge(
            {
              query_hash: [
                { condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }
              ],
              'filter' => 'custom onboarding'
            }
          )
        )
        expect(request_filter.valid?(:index)).to be_falsey
      end

      it 'invalid requester with email' do
        spec_params = request_params.merge(
          {
            'email' => 'syndinvalid@freshworks.com',
            query_hash: [
              { condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }
            ]
          }
        )
        request_filter = Onboarding::CustomRequestFilterValidation.new(spec_params)
        expect(request_filter.valid?(:index)).to be_falsey
      end

      it 'invalid requester without email' do
        requester_id = User.last.id * 10
        request_filter = Onboarding::CustomRequestFilterValidation.new(
          request_params.except('email').merge('requester_id' => requester_id)
        )
        expect(request_filter.valid?(:index)).to be_falsey
      end
    end
  end

  describe '#validate_query_hash' do
    let(:invalid_query_hash) do
      [{ condition: '', operator: 'invalid_operator', value: '', type: 'default' }]
    end

    let(:multiple_invalid_query_hash) do
      [
        { condition: '', operator: 'invalid_operator', value: '', type: 'default' },
        { condition: 'created_at', operator: 'invalid_operator2', value: '', type: 'invalid_type' }
      ]
    end

    it 'validates invalid query hash and adds formatted errors' do
      request_filter = Onboarding::CustomRequestFilterValidation.new(
        request_params.merge(query_hash: invalid_query_hash)
      )
      expect(request_filter.valid?(:index)).to be_falsey
      expect(request_filter.errors.attribute_names).to include(:"query_hash[0]")
    end

    it 'validates multiple invalid query hashes and adds errors for each' do
      request_filter = Onboarding::CustomRequestFilterValidation.new(
        request_params.merge(query_hash: multiple_invalid_query_hash)
      )
      expect(request_filter.valid?(:index)).to be_falsey
      expect(request_filter.errors.attribute_names).to include(:"query_hash[0]")
      expect(request_filter.errors.attribute_names).to include(:"query_hash[1]")
    end

    it 'formats error messages correctly when ErrorHelper returns an array' do
      query_hash = [{ condition: '', operator: 'invalid_operator', value: '', type: 'default' }]

      request_filter = Onboarding::CustomRequestFilterValidation.new(
        request_params.merge(query_hash: query_hash)
      )

      allow(ErrorHelper).to receive(:format_error).and_return([
        double(field: 'condition', message: 'is required'),
        double(field: 'operator', message: 'is invalid')
      ])

      request_filter.valid?(:index)

      expect(ErrorHelper).to have_received(:format_error)

      expect(request_filter.errors[:"query_hash[0]"]).to be_present
    end

    it 'formats error messages correctly when ErrorHelper returns a single message' do
      query_hash = [{ condition: '', operator: 'invalid_operator', value: '', type: 'default' }]

      request_filter = Onboarding::CustomRequestFilterValidation.new(
        request_params.merge(query_hash: query_hash)
      )

      allow(ErrorHelper).to receive(:format_error).and_return(
        double(field: 'condition', message: 'is required')
      )

      request_filter.valid?(:index)

      expect(ErrorHelper).to have_received(:format_error)

      expect(request_filter.errors[:"query_hash[0]"]).to be_present
    end
  end

  describe '#supported_custom_field_names' do
    it 'returns an empty array' do
      request_filter = Onboarding::CustomRequestFilterValidation.new(request_params)
      expect(request_filter.supported_custom_field_names('Onboarding')).to eq([])
    end
  end
end