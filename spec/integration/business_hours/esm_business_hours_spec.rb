# frozen_string_literal: true

RSpec.describe 'API Business Hours V2', type: :request do
  include Integration::Core::BusinessHoursApiHelper
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:read_headers) { headers.except('CONTENT_TYPE') }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  before do
    @account.make_current
    enable_feature(:multiple_business_hours)
  end

  after do
    @account.make_current
    disable_feature(:multiple_business_hours)
  end

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  let(:bh_name) { "Business Hours #{SecureRandom.hex(4)}" }
  let(:bh_description) { "Test description #{SecureRandom.hex(4)}" }
  let(:test_business_hour) do
    result = create_business_hour!(
      headers: cookie_headers,
      name: bh_name,
      description: bh_description,
      time_zone: 'Chennai',
      business_time_data: {
        working_hours: {
          '1' => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
          '2' => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
          '3' => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
          '4' => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
          '5' => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' }
        },
        weekdays: [1, 2, 3, 4, 5],
        fullweek: false
      },
      holiday_data: [['Jun 30', 'Holiday One'], ['Jul 01', 'Holiday Two']]
    )
    restore_test_context
    result
  end
  let(:business_hour_id) { test_business_hour['id'] }

  def expect_business_hour_fields(business_hour)
    aggregate_failures 'business hour fields' do
      expect_business_hour_metadata(business_hour)
      expect_business_hour_weekday_hours(business_hour['service_desk_hours'])
      expect_business_hour_holiday_list(business_hour['list_of_holidays'])
    end
  end

  def expect_business_hour_metadata(business_hour)
    aggregate_failures 'business hour metadata' do
      expect(business_hour['description']).to eq(bh_description)
      expect(business_hour['is_default']).to be(false)
      expect(business_hour['time_zone']).to be_present
    end
  end

  def expect_business_hour_weekday_hours(hours)
    aggregate_failures 'weekday hours' do
      %w[monday tuesday wednesday thursday friday].each do |day|
        expect(hours[day]['beginning_of_workday']).to eq('08:00')
        expect(hours[day]['end_of_workday']).to eq('17:00')
      end
    end
  end

  def expect_business_hour_holiday_list(holidays)
    aggregate_failures 'holidays' do
      expect(holidays[0]['holiday_date']).to eq('--06-30')
      expect(holidays[1]['holiday_date']).to eq('--07-01')
      expect(holidays[0]['holiday_name']).to eq('Holiday One')
      expect(holidays[1]['holiday_name']).to eq('Holiday Two')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  LIST
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/business_hours' do
    it 'lists all business hours with expected fields', testID: '61648954' do
      test_business_hour
      restore_test_context

      get '/api/v2/business_hours', headers: read_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = JSON.parse(response.body)
      bh = json['business_hours'].find { |b| b['name'] == bh_name }
      expect(bh).to be_present
      expect_business_hour_fields(bh)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  VIEW
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/business_hours/:id' do
    it 'returns business hour details by id', testID: '61648955' do
      get "/api/v2/business_hours/#{business_hour_id}", headers: read_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = JSON.parse(response.body)
      expect_business_hour_fields(json['business_hours'])
    end

    it 'returns 404 for non-existent business hour id', testID: '61648956' do
      get '/api/v2/business_hours/0', headers: read_headers

      expect(response).to have_http_status(:not_found)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  AUTHORIZATION
  # ════════════════════════════════════════════════════════════════

  context 'with unauthorized agent' do
    let(:it_agent_role) { @account.roles.find_by(name: 'IT Agent') }
    let(:restricted_agent_data) do
      agent = create_agent!(
        headers: cookie_headers,
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
      )
      restore_test_context
      agent
    end
    let(:restricted_user) { @account.users.find(restricted_agent_data['id']) }
    let(:restricted_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(restricted_user)
      }
    end
    let(:restricted_read_headers) { restricted_headers.except('CONTENT_TYPE') }

    it 'returns access denied for GET business_hours/:id without admin privilege', testID: '61648957' do
      get '/api/v2/business_hours/0', headers: restricted_read_headers

      expect(response).to have_http_status(:forbidden)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('access_denied')
    end

    it 'returns access denied for GET business_hours index without admin privilege', testID: '61648957' do
      get '/api/v2/business_hours', headers: restricted_read_headers

      expect(response).to have_http_status(:forbidden)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('access_denied')
    end
  end
end
