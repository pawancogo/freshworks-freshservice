# frozen_string_literal: true
RSpec.describe Onboarding::RequestFilterValidation do
  params = {
    cache: true,
    filter: 'my_open',
    order_by: 'created_at',
    order_type: 'desc',
    page: 1,
    per_page: 30,
    query_hash: [
      {
        value: [
          { id: 15857164, name: 'agent name' }
        ],
        condition: 'requester_id',
        operator: 'is_in',
        type: 'default'
      },
      {
        value: '12',
        condition: 'ticket_id',
        operator: 'is',
        type: 'default'
      },
      {
        value: %w[1 3 2 4],
        condition: 'status',
        operator: 'is_in',
        type: 'default'
      },
      {
        value: 'six_months',
        condition: 'created_at',
        operator: 'is_greater_than',
        type: 'default'
      }
    ]
  }
  before do
    @account.reload
    @agent.make_current
    @account.features.employee_onboarding.create
    allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @account.employee_onboarding_form.update_active(true)
  end

  context 'requester_id and email' do
    it 'Should be failed if request_id is not positive' do
      request_params = params.dup
      allow_any_instance_of(Onboarding::RequestFilterValidation).to receive(:requester_by_email).and_return({ id: 0 })
      request_params['email'] = 'sample@freshworks.com'
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors[:requester_id]).to eq(['It should be of type Positive Integer'])
    end
    it 'Should be failed if requester is null' do
      request_params = params.dup
      allow_any_instance_of(Onboarding::RequestFilterValidation).to receive(:requester_by_email).and_return(nil)
      request_params['email'] = 'sample@freshworks.com'
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors[:email].to_json).to include("can't be blank")
    end
    it 'Should be failed if requester_id passed to params is not valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.max + 1
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors[:requester_id].to_json).to include("can't be blank")
    end
    it 'Should not be failed if requester_id passed to params is valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should be failed if email is not string' do
      request_params = params.dup
      request_params['email'] = 123
      allow_any_instance_of(Onboarding::RequestFilterValidation).to receive(:requester_by_email).and_return({ id: 1 })
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors[:email]).to eq(['It should be of type String'])
    end
  end
  context 'validate validate_filter' do
    it 'Should not be failed if filter passed to params is valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should not be failed if filter passed to params null' do
      request_params = params.dup
      request_params.delete(:filter)
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should not be failed if filter passed to params is custom filter' do
      custom_filter = Struct.new(:id)
      filter_id = 123
      allow(Account.current).to receive(:custom_onboarding_request_filters).and_return([custom_filter.new(filter_id)])
      request_params = params.dup
      request_params[:filter] = filter_id
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should be failed if filter passed to params is not valid custom filter' do
      custom_filter = Struct.new(:id)
      filter_id = 124
      allow(Account.current).to receive(:custom_onboarding_request_filters).and_return([custom_filter.new(filter_id)])
      request_params = params.dup
      request_params[:filter] = 123
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors[:filter]).to eq(['Invalid filter, It should be a valid filter'])
    end
  end
  context 'validate fallback' do
    it 'Should not be failed if fallback is valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['filter'] = 'new_and_my_open'
      request_params.delete(:query_hash)
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      filter.validate_fallback
      expect(filter.errors.blank?).to be true
    end

    it 'Should be failed for validate_fallback if query_hash is present' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['filter'] = 'new_and_my_open'
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      filter.validate_fallback
      expect(filter.errors).to include('fallback')
    end

    it 'Should be failed for validate_fallback if order_by is not created_at' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['filter'] = 'new_and_my_open'
      request_params.delete(:query_hash)
      request_params['order_by'] = 'updated_at'
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      filter.validate_fallback
      expect(filter.errors).to include('fallback')
    end

    it 'Should be failed for validate_fallback if filter is not in fallback list' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      filter.validate_fallback
      expect(filter.errors).to include('fallback')
    end

    it 'Should not be failed for fallback request params' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['fallback'] = 'db'

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      expect(filter.valid?).to be true
    end
    it 'Should be failed for not allowed fallback request params' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['fallback'] = 'db1'

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)
      expect(filter.valid?).to be false
    end
  end
  context 'validate include filter' do
    it 'Should not be failed if include passed to params is valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['include'] = ' requester , status '

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should not be failed if include passed to params is empty string' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['include'] = ''

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should be failed if include passed to params is not string' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['include'] = 1234

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
    end
    it 'Should be failed if include passed to params is not part of allowed array' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first
      request_params['include'] = 'requester,status1'

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
    end
  end
  context 'validate status filter' do
    it 'Should not be failed for status passed to params is valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first.to_s
      request_params['status'] = '1,2'

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be true
    end
    it 'Should be failed if status passed to params is not valid' do
      request_params = params.dup
      request_params['requester_id'] = Account.current.all_users.ids.first.to_s
      request_params['status'] = (FormService::EmpOnboardingConstants::STATUS.values.last + 1).to_s

      filter = Onboarding::RequestFilterValidation.new(request_params, nil, true)

      expect(filter.valid?).to be false
      expect(filter.errors).to include(:status)
    end
  end

  it 'should validate fallback function' do
    request_params = params.dup
    request_params['email'] = Account.current.user_emails.map(&:email).first
    item = OnboardingRequest.new
    filter = Onboarding::RequestFilterValidation.new(request_params, item, true)
    expect(filter.valid?).to be true
  end
end

