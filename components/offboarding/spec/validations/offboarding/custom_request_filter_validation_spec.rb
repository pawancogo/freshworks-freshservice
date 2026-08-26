# frozen_string_literal: true

RSpec.describe Offboarding::CustomRequestFilterValidation do

  before do
    @account.reload
    @agent.make_current
    @request_params = {
      email: @agent.email,
      module_type: 'Offboarding',
      query_hash: [{ condition: 'created_at', operator: 'is_greater_than', value: 'six_months', 'type': 'default' }]
    }.with_indifferent_access
  end

  it 'validates request filter successfully' do
    status = Offboarding::Constants::STATUS.values.first
    updated_since = (DateTime.now - 10.days).to_s
    item = double
    order_by = Offboarding::Filter.sort_field_options.map(&:last).map(&:to_s).last
    allow(item).to(receive(:attributes).and_return({}))
    request_filter = Offboarding::CustomRequestFilterValidation.new(
      @request_params.merge(status: status, updated_since: updated_since, order_by: order_by),
      item
    )
    expect(request_filter.valid?).to(eq(true))
  end

  describe '#verify_requester' do

    it 'checks email being invalid' do
      request_filter = Offboarding::CustomRequestFilterValidation.new(@request_params.merge(email: 'xyz'))
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors[:email].to_json).to include("can't be blank")
    end

    it 'checks requester being invalid' do
      requester_id = User.last.id + 1
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.except(:email).merge(requester_id: requester_id)
      )
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors[:requester_id].to_json).to include("can't be blank")
    end
  end

  describe '#validate_include' do

    it 'passes if empty include values are passed' do
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(include: '')
      )
      request_filter.validate_include
      expect(request_filter.errors.full_messages).to(eq([]))
    end

    it 'checks if include values are valid' do
      valid_includes = Offboarding::ApiOffboardingConstants::SIDE_LOADING_PRIVATE_API
      include = valid_includes.join(',')
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(include: include)
      )
      expect(request_filter.valid?).to(eq(true))
    end

    it 'checks if include values are invalid' do
      valid_includes = Offboarding::ApiOffboardingConstants::SIDE_LOADING_PRIVATE_API
      include = 'xyz'
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(include: include)
      )
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors.full_messages)
        .to(eq(["Include It should be one of these values: '#{valid_includes.join(', ')}'"]))
    end
  end

  describe '#validate_filter' do

    it 'passes for default offboarding filter' do
      filter = Offboarding::Filter.default_views.first[:id]
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(filter: filter)
      )
      expect(request_filter.valid?).to(eq(true))
    end

    it 'passes for custom offboarding request filter' do
      custom_offboarding_request_filter = double
      allow(custom_offboarding_request_filter).to(receive(:id)).and_return(123)
      allow(Account.current)
        .to(receive(:custom_offboarding_request_filters))
        .and_return([custom_offboarding_request_filter])
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(filter: 123)
      )
      expect(request_filter.valid?).to(eq(true))
    end

    it 'fails for invalid filter' do
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(filter: 456)
      )
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors.full_messages).to(eq(['Filter Invalid filter, It should be a valid filter']))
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
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(query_hash: invalid_query_hash)
      )
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors.attribute_names).to include(:"query_hash[0]")
    end

    it 'validates multiple invalid query hashes and adds errors for each' do
      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(query_hash: multiple_invalid_query_hash)
      )
      expect(request_filter.valid?).to(eq(false))
      expect(request_filter.errors.attribute_names).to include(:"query_hash[0]")
      expect(request_filter.errors.attribute_names).to include(:"query_hash[1]")
    end

    it 'formats error messages correctly when ErrorHelper returns an array' do
      allow(ErrorHelper).to receive(:format_error).and_return([
        double(field: 'condition', message: 'is required'),
        double(field: 'operator', message: 'is invalid')
      ])

      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(query_hash: invalid_query_hash)
      )
      request_filter.valid?

      error_message = request_filter.errors[:"query_hash[0]"].first
      expect(error_message).to include('condition: is required & operator: is invalid')
    end

    it 'formats error messages correctly when ErrorHelper returns a single message' do
      allow(ErrorHelper).to receive(:format_error).and_return(
        double(field: 'condition', message: 'is required')
      )

      request_filter = Offboarding::CustomRequestFilterValidation.new(
        @request_params.merge(query_hash: invalid_query_hash)
      )
      request_filter.valid?

      error_message = request_filter.errors[:"query_hash[0]"].first
      expect(error_message).to include('condition: is required')
    end
  end

  describe '#supported_custom_field_names' do
    it 'returns an empty array' do
      request_filter = Offboarding::CustomRequestFilterValidation.new(@request_params)
      expect(request_filter.supported_custom_field_names('Offboarding')).to eq([])
    end
  end
end
