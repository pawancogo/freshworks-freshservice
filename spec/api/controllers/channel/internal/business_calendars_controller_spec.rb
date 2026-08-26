require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe BusinessCalendarsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      end
      it "get all business calendars" do
        get(:index, controller_params)
        assert_response(200)
      end
      it "business calendar default" do
        get(:index, controller_params(:filter => "default"))
        assert_response(200)
      end
      it "renders the business calendar blueprint as json" do
        get(:index, controller_params)
        expect(assigns(:response_data)).to(eq(BusinessCalendarBlueprint.render_as_hash(@account.business_calendar, :view => :public_api, :root => :business_calendar)))
      end
      it "default renders the business calendar blueprint as json" do
        get(:index, controller_params(:filter => "default"))
        expect(assigns(:response_data)).to(eq(BusinessCalendarBlueprint.render_as_hash([@account.default_business_calendar], view: :public_api, root: :business_calendar)))
      end

      describe 'business_hours endpoint' do
        it 'calculates business hours between two timestamps successfully' do
          previous_time = '2024-10-21 09:00:00'
          action_time = '2024-10-21 17:00:00'

          params = controller_params(previous_action_time: previous_time, action_time: action_time)[:params]
          get(:business_hours, params: params)

          assert_response(200)
          expect(assigns(:response_data)).to have_key(:time_in_bhrs)
          expect(assigns(:response_data)[:time_in_bhrs]).to be_a(Numeric)
          expect(assigns(:response_data)[:time_in_bhrs]).to be >= 0
        end

        it 'calculates business hours across multiple working days' do
          previous_time = '2024-10-21 09:00:00' # Monday
          action_time = '2024-10-23 15:00:00'   # Wednesday

          params = controller_params(previous_action_time: previous_time, action_time: action_time)[:params]
          get(:business_hours, params: params)

          assert_response(200)
          expect(assigns(:response_data)[:time_in_bhrs]).to be > 0
          # Should be approximately 24 hours (3 days * 8 hours)
          expect(assigns(:response_data)[:time_in_bhrs]).to be_within(3600).of(86400)
        end

        it 'returns 400 when previous_action_time is missing' do
          get(:business_hours, params: controller_params(action_time: '2024-10-21 17:00:00')[:params])
          assert_response(400)
        end

        it 'returns 400 when action_time is missing' do
          get(:business_hours, params: controller_params(previous_action_time: '2024-10-21 09:00:00')[:params])
          assert_response(400)
        end

        it 'returns 400 when both time parameters are missing' do
          get(:business_hours, params: controller_params[:params])
          assert_response(400)
        end

        it 'calculates business hours when previous_action_time is after action_time' do
          previous_time = '2024-10-21 17:00:00' # Later time
          action_time = '2024-10-21 09:00:00'   # Earlier time

          params = controller_params(previous_action_time: previous_time, action_time: action_time)[:params]
          get(:business_hours, params: params)

          assert_response(200)
          expect(assigns(:response_data)[:time_in_bhrs]).to be_a(Numeric)
        end

        it 'returns zero business hours when both timestamps are the same' do
          same_time = '2024-10-21 12:00:00'
          params = controller_params(previous_action_time: same_time, action_time: same_time)[:params]
          get(:business_hours, params: params)

          assert_response(200)
          expect(assigns(:response_data)[:time_in_bhrs]).to eq(0)
        end
      end
    end
  end
end
