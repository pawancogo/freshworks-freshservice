# frozen_string_literal: true
require 'spec_helper'
require_relative './cloud_sync_spec_helper'

module Users
  module CloudSync
    class CloudSyncSpec
      describe Workers::CloudSync::InitiatePoller, type: :worker do
        let(:args) { { some: 'args' } }
        let(:worker) { described_class.new }

        before do
          allow(worker).to receive(:queue_attributes).and_return({ 'ApproximateNumberOfMessages' => '10000' })
          allow(worker).to receive(:pollers_count).and_return(2)
        end

        it 'enqueues the correct number of pollers' do
          worker.perform(args)
        end
        it 'shoult not enqueues since message is too low' do
          allow(worker).to receive(:queue_attributes).and_return({ 'ApproximateNumberOfMessages' => '10' })
          worker.perform(args)
        end
      end

      describe Users::CloudSync::MessageHandler, type: :worker do
        include Users::CloudSync::CloudSyncSpecHelper

        before do
        end

        context 'when action is CREATE' do
          it 'creates a user with valid data' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user, generate_user])
            enqueue_user_creation(payload)
            email = payload.dig(:payload, 0, 0, :data, :email)
            @user = User.find_by(email: email)
            expect(@user).not_to be_nil
          end
          it 'creates a user with valid data without department' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            payload[:payload][0][0][:data].delete(:department_id)
            enqueue_user_creation(payload)
            email = payload.dig(:payload, 0, 0, :data, :email)
            @user = User.find_by(email: email)
            expect(@user).not_to be_nil
          end
          it 'does not create a new user if same email exists with different external ID' do
            email = Faker::Internet.unique.email
            existing_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            create_existing_user_in_db(email: email, external_id: existing_external_id)
            new_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            user = generate_user(email: email, external_id: new_external_id)
            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: new_external_id)
            expect(user_from_db).to be_nil
          end
          it 'does not create a new user if secondry email exists with different external ID' do
            email = Faker::Internet.unique.email
            existing_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            create_existing_user_in_db(email: email, external_id: existing_external_id)
            new_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            user = generate_user(secondary_emails: [email], external_id: new_external_id)
            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: new_external_id)
            expect(user_from_db).to be_nil
          end
          it 'does not create a new user if secondry email and primary email are same' do
            email = Faker::Internet.unique.email
            user = generate_user(email: email, secondary_emails: [email])
            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            enqueue_user_creation(payload)
            user_from_email = User.find_by(email: email)
            expect(user_from_email).to be_nil
          end
          it 'does not create a new user if email exists with different external ID for freshid accounts' do
            email = Faker::Internet.unique.email
            existing_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            create_existing_user_in_db(email: email, external_id: existing_external_id)
            allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
            allow(Freshid::V2::Models::User).to receive(:find_by_alias).and_return(Freshid::V2::Models::User.new({ email:  email}))
            new_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            user = generate_user(secondary_emails: [email], external_id: new_external_id)
            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: new_external_id)
            expect(user_from_db).to be_nil
          end
          it 'does not create a new user if email is not sent in payload' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            payload[:payload][0][0][:data].delete(:email)
            payload[:payload][0][0][:data].delete(:secondary_emails)
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: payload[:payload][0][0][:data][:external_id])
            expect(user_from_db).to be_nil
          end
          it 'does not create a new user if email is not sent and secondry email is present' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            payload[:payload][0][0][:data].delete(:email)
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: payload[:payload][0][0][:data][:external_id])
            expect(user_from_db).to be_nil
          end
          it 'does create a new user if login_with_alias? is true and email is not alreayd taken' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(false))
            enqueue_user_creation(payload)
            user_from_db = User.find_by(external_id: payload[:payload][0][0][:data][:external_id])
            expect(user_from_db).not_to be_nil
          end
          it 'creates a user with invalid metadata' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            payload[:metadata][:sub_category] = 'kumar'
            enqueue_user_creation(payload)
            email = payload.dig(:payload, 0, 0, :data, :email)
            @user = User.find_by(email: email)
            expect(@user).to be_nil
          end
          it 'creates a user with wrong arguments should raise an exception' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            payload[:metadata][:sub_category] = 'kumar'
            expect_any_instance_of(Users::CloudSync::MessageHandler).to receive(:initialize_message).and_raise(ArgumentError)
            enqueue_user_creation(payload)
            email = payload.dig(:payload, 0, 0, :data, :email)
            @user = User.find_by(email: email)
            expect(@user).to be_nil
          end
          it 'creates a user without email should throw error' do
            payload = build_user_payload(payload_type: "USER_CREATE", users: [generate_user, generate_user])
            email = payload[:payload][0][0][:data].delete(:email)
            enqueue_user_creation(payload)
            @user = User.find_by(email: email)
            expect(@user).to be_nil
          end
        end
        context 'when action is update' do
          it 'Update a user when user is already present' do
            existing_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            create_existing_user_in_db(email: nil, external_id: existing_external_id)
            user = generate_user(external_id: existing_external_id)

            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            enqueue_user_creation(payload)
            @user = User.find_by(external_id: existing_external_id)
            expect(@user.description).to eq user[0][:data][:description]
          end
          it 'Update a user when user is already present without department id' do
            existing_external_id = Faker::Alphanumeric.alphanumeric(number: 24)
            create_existing_user_in_db(email: nil, external_id: existing_external_id)
            user = generate_user(external_id: existing_external_id)
            payload = build_user_payload(payload_type: "USER_CREATE", users: [user])
            payload[:payload][0][0][:data].delete(:department_id)
            enqueue_user_creation(payload)
            @user = User.find_by(external_id: existing_external_id)
            expect(@user.description).to eq user[0][:data][:description]
          end
          it 'should not Update a user when email is already present with diff. user' do
            user_payload1 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload1[:payload][0][0][:data][:email], external_id: user_payload1[:payload][0][0][:data][:external_id])
            user_payload2 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload2[:payload][0][0][:data][:email], external_id: user_payload2[:payload][0][0][:data][:external_id])
            email = user_payload2.dig(:payload, 0, 0, :data, :email)
            user_payload2[:payload][0][0][:data][:email] = user_payload1[:payload][0][0][:data][:email]
            enqueue_user_creation(user_payload2)
            @user = User.find_by(email: email)
            expect(@user.description).to be_nil
          end
          it 'should not Update a user when email is already present with diff. user when freshid is enabled' do
            user_payload1 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload1[:payload][0][0][:data][:email], external_id: user_payload1[:payload][0][0][:data][:external_id])
            user_payload2 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload2[:payload][0][0][:data][:email], external_id: user_payload2[:payload][0][0][:data][:external_id])
            email = user_payload2.dig(:payload, 0, 0, :data, :email)
            user_payload2[:payload][0][0][:data][:email] = user_payload1[:payload][0][0][:data][:email]
            allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
            allow(Freshid::V2::Models::User).to receive(:find_by_alias).and_return(Freshid::V2::Models::User.new({ email:  email}))
            enqueue_user_creation(user_payload2)
            @user = User.find_by(email: email)
            expect(@user.description).to be_nil
          end
          it 'should not Update a user when email is added in secondry email' do
            user_payload1 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload1[:payload][0][0][:data][:email], external_id: user_payload1[:payload][0][0][:data][:external_id])
            user_payload2 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload2[:payload][0][0][:data][:email], external_id: user_payload2[:payload][0][0][:data][:external_id])
            email = user_payload2.dig(:payload, 0, 0, :data, :email)
            user_payload2[:payload][0][0][:data][:secondary_emails] << email
            enqueue_user_creation(user_payload2)
            @user = User.find_by(email: email)
            expect(@user.description).to be_nil
          end
          it 'should not Update a user when secondry email is already present with diff. user when freshid is enabled' do
            user_payload1 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload1[:payload][0][0][:data][:email], external_id: user_payload1[:payload][0][0][:data][:external_id])
            user_payload2 = build_user_payload(payload_type: "USER_CREATE", users: [generate_user])
            create_existing_user_in_db(email: user_payload2[:payload][0][0][:data][:email], external_id: user_payload2[:payload][0][0][:data][:external_id])
            email = user_payload2.dig(:payload, 0, 0, :data, :email)
            user_payload2[:payload][0][0][:data][:secondary_emails] << user_payload1[:payload][0][0][:data][:email]
            enqueue_user_creation(user_payload2)
            @user = User.find_by(email: email)
            expect(@user.description).to be_nil
          end
        end
        context 'when action is Delete' do
          it 'Delete all the user present in the payload' do
            delete_user1 = generate_delete_user
            delete_user2 = generate_delete_user
            create_existing_user_in_db(email: delete_user1[0][:data][:email], external_id: delete_user1[0][:data][:external_id])
            create_existing_user_in_db(email: delete_user2[0][:data][:email], external_id: delete_user2[0][:data][:external_id])
            payload = build_user_payload(payload_type: "USER_DELETE", users: [delete_user1, delete_user2])
            enqueue_user_creation(payload)
            @user1 = User.find_by(external_id: delete_user1[0][:data][:external_id])
            @user2 = User.find_by(external_id: delete_user2[0][:data][:external_id])
            expect(@user1).to be_nil
            expect(@user2).to be_nil
          end
          it 'should not Delete if the user is not present' do
            delete_user1 = generate_delete_user
            delete_user2 = generate_delete_user
            payload = build_user_payload(payload_type: "USER_DELETE", users: [delete_user1, delete_user2])
            enqueue_user_creation(payload)
            @user1 = User.find_by(external_id: delete_user1[0][:data][:external_id])
            @user2 = User.find_by(external_id: delete_user2[0][:data][:external_id])
            expect(@user1).to be_nil
            expect(@user2).to be_nil
          end
        end
      end
    end
  end
end
