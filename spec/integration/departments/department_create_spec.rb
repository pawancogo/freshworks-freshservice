# frozen_string_literal: true

RSpec.describe 'Department API Create', type: :request do
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::UserManagement::AgentApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  it 'creates a department with name, description, department head, and member', testID: '-' do
    headers['HTTP_COOKIE'] = generate_cookie(user)

    # Create agents for department head and member (prime user)
    head_agent = create_agent!(headers: headers)
    head_user_id = head_agent['user_id'] || head_agent['id']

    member_agent = create_agent!(headers: headers)
    member_user_id = member_agent['user_id'] || member_agent['id']

    dept_name = "Engineering #{SecureRandom.hex(4)}"
    dept_description = 'Department for integration test'

    create_department(
      name: dept_name,
      description: dept_description,
      head_user_id: head_user_id,
      prime_user_id: member_user_id,
      headers: headers
    )

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to include('application/json')

    dept_json = parsed_response['department']
    expect(dept_json).to be_present
    expect(dept_json['id']).to be_present
    expect(dept_json['name']).to eq(dept_name)
    expect(dept_json['description']).to eq(dept_description)
    expect(dept_json['head_user_id']).to eq(head_user_id)
    expect(dept_json['prime_user_id']).to eq(member_user_id)
  end
end
