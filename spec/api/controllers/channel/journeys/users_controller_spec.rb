# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Journeys
    RSpec.describe UsersController, type: :controller, v2_controller: true do
      include ::JsonPattern
      include ::Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'Employee Journeys' do
        let(:expected_keys) { %w[id jrny_guest_user_info name phone user_role] }
        let(:email) { Faker::Internet.email }
        let(:journey_request_id) { Faker::Number.number(digits: 2) }
        let(:invalid_email) { 'plainaddress' }

        before(:each) do
          Account.current.features.journeys.create if !Account.current.features_included?(:journeys)
        end

        context 'When Journey feature is not present' do
          it '#Guest user creation should return access denied' do
            Account.current.features.journeys.destroy
            post :create, params: { email: Faker::Internet.email, journey_request_id: Faker::Number.number(digits: 2) }, format: :json
            assert_response(403)
          end
        end

        context 'When Journey feature present and params is valid on #Create' do
          let(:user_role) { User::USER_TYPE_CODE[:guest_user] }
          let(:phone_number) { ContactConstants::DEFAULT_PHONE_NUMBER }
          let(:text_uc01) { {jrny_guest_user_info: {email: email, journey_request_id: journey_request_id}} }
          let(:user) { Account.current.all_contacts.find_by(id: JSON.parse(response.body)['requester']['id']) }

          it '#Guest user creation should be successful' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            response_data = JSON.parse(response.body)
            expect(response_data.size).to(eq(1))
            expect(response_data['requester'].keys).to(eq(expected_keys))
          end

          it '#Guest user creation should be successful and validate email should be not be set' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            expect(user.email).to(eq(nil))
          end

          it '#Guest user creation should be successful and validate name should be part suffix of @ in given email' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            expect(user.name).to(eq(email.split('@').first))
          end

          it '#Guest user creation should be successful and validate phone_number' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            expect(user.phone).to(eq(phone_number))
          end

          it '#Guest user creation should be successful and validate user_role' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            expect(user.user_role).to(eq(user_role))
          end

          it '#Guest user creation should be successful and validate text_uc01 shoule be set' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(201)
            expect(user.preferences[:user_preferences]).to(eq(text_uc01))
          end

          it '#Guest user creation should be successful and refelct in all_contacts' do
            all_contacts_count = Account.current.all_contacts.count
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            Account.current.all_contacts.count.should eql all_contacts_count + 1
          end
        end

        context 'When Journey feature present and params is invalid on #Create' do
          it '#Guest user creation should return bad_request with error message on email is not passed' do
            post :create, params: { journey_request_id: journey_request_id }, format: :json
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('email', 'It should be of type String', code: 'missing_field')])
          end

          it '#Guest user creatiion should return bad_request with error message on invalid email is passed' do
            post :create, params: { email: invalid_email, journey_request_id: journey_request_id }, format: :json
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('email', "It should be in the 'valid email address' format", code: 'invalid_value')])
          end

          it '#Guest user creation should return bad_request with error message on journey_request_id is not passed' do
            post :create, params: { email: email }, format: :json
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('journey_request_id', 'This field cannot be empty', code: 'missing_field')])
          end

          it '#Guest user creatiion should return bad_request with error message on invalid journey_request_id is passed' do
            post :create, params: { email: email, journey_request_id: '843277' }, format: :json
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('journey_request_id', 'The value provided is of type String.It should be of type Integer', code: 'datatype_mismatch')])
          end

          it '#Guest user creatiion should fail when item is not saved' do
            user_create_instance2 = instance_double(ServiceObjects::User::UserCreate)
            user_params = { account_id: Account.current.id, name: email.split('@').first, phone: ContactConstants::DEFAULT_PHONE_NUMBER, user_role: User::USER_TYPE_CODE[:guest_user],
                preferences: { user_preferences: { jrny_guest_user_info: {email: email, journey_request_id: journey_request_id} } }
              }
            test_user = User.new(first_name: Faker::Lorem.characters(number: 10), phone: ContactConstants::DEFAULT_PHONE_NUMBER)
            allow(ServiceObjects::User::UserCreate).to receive(:new)
                                                         .with(hash_including(user_params: user_params))
                                                         .and_return(user_create_instance2)
            allow(user_create_instance2).to receive(:call).and_return(nil)
            allow(user_create_instance2).to receive(:user).and_return(test_user)
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            expect(response).to have_http_status(500)
          end
        end

        context 'When Journey feature present and params is valid on #Update' do
          let(:guest_user_id) do
            JSON.parse(post(:create, params: { email: email, journey_request_id: journey_request_id }, format: :json).body)['requester']['id']
          end
          let(:updated_email) { 'test@gmail.com' }
          let(:text_uc01) { {user_preferences: {jrny_guest_user_info: {email: updated_email, journey_request_id: journey_request_id}}} }

          it '#Guest user udpate should be successful' do
            patch :update, params: { id: guest_user_id, email: updated_email }, format: :json
            assert_response(200)
            response_data = JSON.parse(response.body)
            expect(response_data.size).to(eq(1))
            expect(response_data['requester'].keys).to(eq(expected_keys))
          end

          it '#Guest user update should be successful and validate name should be part suffix of @ in updated_email' do
            patch :update, params: { id: guest_user_id, email: updated_email }, format: :json
            assert_response(200)
            user = Account.current.all_contacts.find_by(id: JSON.parse(response.body)['requester']['id'])
            expect(user.name).to(eq(updated_email.split('@').first))
          end

          it '#Guest user creation should be successful and validate email to be updated in text_uc01' do
            patch :update, params: { id: guest_user_id, email: updated_email }, format: :json
            assert_response(200)
            users_textuc01_email = Account.current.all_contacts.find_by(id: JSON.parse(response.body)['requester']['id']).text_uc01[:user_preferences][:jrny_guest_user_info][:email]
            expect(users_textuc01_email).to(eq(text_uc01[:user_preferences][:jrny_guest_user_info][:email]))
          end
        end

        context 'When Journey feature present and params is invalid on #Update' do
          let(:guest_user_id) do
            JSON.parse(post(:create, params: { email: email, journey_request_id: journey_request_id }, format: :json).body)['requester']['id']
          end
          let(:updated_email) { 'test@gmail.com' }

          it '#Guest user udpate should return bad_request with error message on email is not passed' do
            patch :update, params: { id: guest_user_id }, format: :json
            expect(response).to have_http_status(:bad_request)
            response_data = JSON.parse(response.body)
            expect(response_data['message']).to eq('Your update call does not have any parameter. Atleast one parameter is required.')
          end

          it '#Guest user udpate should return bad_request with error message on invalid email is passed' do
            patch :update, params: { id: guest_user_id, email: invalid_email }, format: :json
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('email', "It should be in the 'valid email address' format", code: 'invalid_value')])
          end

          it '#Guest user udpate should fail when item is not saved' do
            user_update_instance2 = instance_double(ServiceObjects::User::UserUpdate)
            user_params = { name: updated_email.split('@').first, preferences: { user_preferences: { jrny_guest_user_info: { email: updated_email, journey_request_id: journey_request_id } } } }
            test_user = User.new(first_name: Faker::Lorem.characters(number: 10), phone: ContactConstants::DEFAULT_PHONE_NUMBER)
            allow(ServiceObjects::User::UserUpdate).to receive(:new)
                                                         .with(hash_including(user_params: user_params, user_id: guest_user_id))
                                                         .and_return(user_update_instance2)
            allow(user_update_instance2).to receive(:call).and_return(nil)
            allow(user_update_instance2).to receive(:user).and_return(test_user)
            post :update, params: { id: guest_user_id, email: updated_email }, format: :json
            expect(response).to have_http_status(500)
          end
        end

        context 'When Journey feature present and params is valid on #Deactivate' do
          let(:guest_user_id) do
            JSON.parse(post(:create, params: { email: email, journey_request_id: journey_request_id }, format: :json).body)['requester']['id']
          end

          it '#Guest user Deactivate should be successful' do
            delete :destroy, params: { id: guest_user_id }, format: :json
            assert_response(204)
          end

          it '#Guest user Deactivate should be return 404 when given user is not present' do
            delete :destroy, params: { id: Faker::Number.number(digits: 5)  }, format: :json
            assert_response(404)
          end

          it '#Guest user Deactivate should be successful and validate user should be deactivated' do
            delete :destroy, params: { id: guest_user_id }, format: :json
            assert_response(204)
            user = Account.current.all_contacts.find_by(id: guest_user_id)
            expect(user.deleted).to(eq(true))
          end

          it '#Normal user Deactivate when user params and user id is nil' do
            user = @account.users.create(name: Faker::Name.name, email: Faker::Internet.email)
            allow_any_instance_of(UserUpdateService).to(receive(:user).and_return(user))
            UserUpdateService.new({ user_params: {}, user_id: nil }).call
            assert_response(200)
          end
        end

        context 'When Journey feature present and params is valid on #Forget' do
          let(:guest_user_id) do
            JSON.parse(post(:create, params: { email: email, journey_request_id: journey_request_id }, format: :json).body)['requester']['id']
          end
          let(:user) { Account.current.all_contacts.find_by(id: guest_user_id) }

          it '#Guest user Forget should be successful' do
            delete :forget, params: { id: guest_user_id }, format: :json
            assert_response(204)
          end

          it '#Guest user Forget should be return 404 when given user is not present' do
            delete :forget, params: { id: Faker::Number.number(digits: 5) }, format: :json
            assert_response(404)
          end

          it '#Guest user Forget should be successful and validate user should be forgetten' do
            delete :forget, params: { id: guest_user_id }, format: :json
            assert_response(204)
            expect(user.delta).to(eq(false))
          end

          it '#Guest user Forget should be successful and validate user name should be Forgotten User' do
            delete :forget, params: { id: guest_user_id }, format: :json
            assert_response(204)
            expect(user.name).to(eq('Forgotten User'))
          end
        end

        context 'When Journey feature present #business user cases' do
          let(:email) { Account.current.users.first.email }
          let(:all_contacts_count) { Account.current.all_contacts.count }

          it '#if given email is already presnt in system, Guest user creation should not happen' do
            post :create, params: { email: email, journey_request_id: journey_request_id }, format: :json
            assert_response(200)
            response_data = JSON.parse(response.body)
            expect(response_data.size).to(eq(1))
            expect(Account.current.all_contacts.find_by(id: JSON.parse(response.body)['requester']['id']).email).to(eq(email))
            expect(response_data['requester'].keys).to(eq(expected_keys))
            Account.current.all_contacts.count.should eql all_contacts_count
          end
        end
      end
    end
  end
end
