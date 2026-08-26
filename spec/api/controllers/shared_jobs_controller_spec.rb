# frozen_string_literal: true
require 'spec_helper'

RSpec.shared_examples 'invalid request id' do
  it 'show with invalid request id' do
    request_id = SecureRandom.uuid
    get :show, params: merge_params({ id: request_id })
    assert_response(404)
  end
end

RSpec.shared_examples 'intermediate status job' do
  it 'show with intermediate status job' do
    request_id = SecureRandom.uuid
    allow(AuthHelper).to(receive(:get_token_user).and_return(@user))
    update_job_details_in_redis(Account.current.id, request_id, status_id: AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['IN_PROGRESS'], user_id: @user.id)
    get :show, params: merge_params({ id: request_id })
    assert_response(200)
    actual_response = parse_response(response.body)
    expect(actual_response['status']).to(eq('in progress'))
  end
end

RSpec.shared_examples 'successful status job' do
  it 'show with successful job' do
    request_id = SecureRandom.uuid
    expected_response = { relationships: ([
      {
        'success': true,
        'relationship': {
          'id': 5,
          'relationship_type_id': 1,
          'primary_id': 5,
          'primary_type': 'asset',
          'secondary_id': 1,
          'secondary_type': 'asset',
          'created_at': '2024-08-06T13:19:45+05:30',
          'updated_at': '2024-08-06T13:19:45+05:30'
        }
      }
    ]) }
    allow(AuthHelper).to(receive(:get_token_user).and_return(@user))
    allow(CloudAdapter::Storage).to(receive(:read).and_return(expected_response.to_json))
    update_job_details_in_redis(Account.current.id, request_id, status_id: AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'], user_id: @user.id)
    get :show, params: merge_params({ id: request_id })
    assert_response(200)
    expected_response['status'] = 'success'
    match_json(expected_response)
  end
end

RSpec.shared_examples 'access denied' do
  it 'should return access denied if user id does not match' do
    request_id = SecureRandom.uuid
    allow(AuthHelper).to(receive(:get_token_user).and_return(@user))
    update_job_details_in_redis(Account.current.id, request_id, status_id: AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['IN_PROGRESS'], user_id: @user.id + 1)
    get(:show, params: merge_params({ id: request_id }))
    assert_response(403)
  end
end
