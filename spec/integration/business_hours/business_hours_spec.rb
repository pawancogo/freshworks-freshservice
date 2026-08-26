# frozen_string_literal: true

RSpec.describe 'API Business Hours Private', type: :request do
  include Integration::Core::BusinessHoursApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current do
      enable_feature(:multiple_business_hours)
    end
  end

  after do
    make_account_current do
      disable_feature(:multiple_business_hours)
    end
  end

  describe 'POST /api/_/business_hours' do
    it 'creates a business hour with custom details and verifies the response', testID: '-' do
      headers['HTTP_COOKIE'] = generate_cookie(user)

      custom_name = "APAC Support Hours #{SecureRandom.hex(4)}"
      custom_time_zone = 'Chennai'
      custom_working_hours = {
        '1' => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
        '2' => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
        '3' => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
        '4' => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
        '5' => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' }
      }
      custom_business_time_data = {
        working_hours: custom_working_hours,
        weekdays: [1, 2, 3, 4, 5],
        fullweek: false
      }

      create_business_hour(
        name: custom_name,
        time_zone: custom_time_zone,
        business_time_data: custom_business_time_data,
        description: 'Custom business hours for APAC region',
        headers: headers
      )

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = parsed_response
      bh = json['business_hours']
      expect(bh['id']).to be_present
      expect(bh['name']).to eq(custom_name)
      expect(bh['time_zone']).to eq(custom_time_zone)
      expect(bh['is_default']).to be false

      hours = bh['service_desk_hours']
      %w[monday tuesday wednesday thursday friday].each do |day|
        expect(hours[day]['beginning_of_workday']).to eq('09:00')
        expect(hours[day]['end_of_workday']).to eq('18:00')
      end

      get_business_hour(id: bh['id'], headers: headers)

      expect(response).to have_http_status(:ok)

      fetched = parsed_response['business_hours']
      expect(fetched['id']).to eq(bh['id'])
      expect(fetched['name']).to eq(custom_name)
      expect(fetched['time_zone']).to eq(custom_time_zone)
    end
  end
end
