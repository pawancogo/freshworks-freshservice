# frozen_string_literal: true

RSpec.describe 'Department to Company MSP Conversion', type: :request do
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::Admin::MspModeHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:msp_enable)
    end
  end

  after do
    make_account_current do |account|
      if account.features_included?(:msp_plugin)
        account.remove_feature(:msp_plugin)
        account.instance_variable_set(:@msp_enabled, nil)
      end
      disable_feature(:msp_enable)
    end
  end

  describe 'Department with head and prime user converts to company in MSP mode' do
    it 'creates a department with head and prime users, enables MSP, and verifies conversion', testID: '-' do
      headers['HTTP_COOKIE'] = generate_cookie(user)

      # ── Step 1: Create agents to serve as department head and prime user ──

      head_agent = create_agent!(headers: headers)
      head_user_id = head_agent['user_id'] || head_agent['id']

      prime_agent = create_agent!(headers: headers)
      prime_user_id = prime_agent['user_id'] || prime_agent['id']

      # ── Step 2: Create a department with head user and prime user (ITSM mode) ──

      dept_name = "Engineering #{SecureRandom.hex(4)}"
      dept_description = 'Department for MSP conversion test'

      create_department(
        name: dept_name,
        description: dept_description,
        head_user_id: head_user_id,
        prime_user_id: prime_user_id,
        headers: headers
      )

      expect(response).to have_http_status(:ok)
      dept_json = parsed_response['department']
      department_id = dept_json['id']

      expect(department_id).to be_present
      expect(dept_json['name']).to eq(dept_name)
      expect(dept_json['description']).to eq(dept_description)
      expect(dept_json['head_user_id']).to eq(head_user_id)
      expect(dept_json['prime_user_id']).to eq(prime_user_id)

      # ── Step 3: Verify department head endpoint returns the head user ──

      get_department_head(id: department_id, headers: headers)

      expect(response).to have_http_status(:ok)
      head_data = parsed_response['head']
      expect(head_data).to be_present
      expect(head_data['id']).to eq(head_user_id)

      # ── Step 4: Enable MSP mode ──

      enable_msp_mode(headers: headers)

      expect(response).to have_http_status(:ok)
      expect(parsed_response['success']).to be true

      make_account_current do |account|
        account.reload
        account.remove_instance_variable(:@msp_enabled) if account.instance_variable_defined?(:@msp_enabled)
        expect(account.msp_enabled?).to be true
      end

      # ── Step 5: Verify department still exists (now conceptually a "company") ──
      # Head and prime user IDs are preserved and exposed via the department API.

      get_department(id: department_id, headers: headers)

      expect(response).to have_http_status(:ok)
      company_json = parsed_response['department']

      expect(company_json['id']).to eq(department_id)
      expect(company_json['name']).to eq(dept_name)
      expect(company_json['description']).to eq(dept_description)
      expect(company_json['head_user_id']).to eq(head_user_id)
      expect(company_json['prime_user_id']).to eq(prime_user_id)
    end
  end
end
