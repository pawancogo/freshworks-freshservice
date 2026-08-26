# frozen_string_literal: true
module Users
  module CloudSync
    module CloudSyncSpecHelper
      def build_user_payload(payload_type:, users: [])
        {
          metadata: build_metadata(payload_type),
          payload: users
        }
      end

      def build_metadata(payload_type)
        {
          origin: 'dash',
          category: 'CLOUD_DISCOVERY',
          sub_category: 'JUMPCLOUD',
          action: 'CREATE',
          started_at: Time.zone.now.iso8601,
          trace_id: SecureRandom.hex(8),
          account_id: 1,
          payload_type: payload_type,
          job_id: "JOB-#{SecureRandom.hex(16)}",
          page_index: 'IN_PROGRESS',
          transaction_id: SecureRandom.hex(16),
          config_id: SecureRandom.uuid,
          app_id: SecureRandom.hex(12),
          tenant_id: 1,
          fs_domain: 'captrust-csc-development.freshservice.com',
          provider_ref_id: 'captrust-api.cloud.tanium.com',
          is_sync_status_enabled: true,
          is_hagrid_payload: true
        }
      end

      def generate_user(overrides = {})
        [
          {
            type: "USER",
            data: {
              first_name: Faker::Name.first_name,
              last_name: Faker::Name.last_name,
              email: Faker::Internet.unique.email,
              secondary_emails: [Faker::Internet.email, Faker::Internet.email],
              phone: Faker::Alphanumeric.alphanumeric(number: 14),
              mobile: Faker::Alphanumeric.alphanumeric(number: 15),
              description: Faker::Lorem.sentence(word_count: 4),
              job_title: Faker::Job.title,
              address: Faker::Address.full_address,
              location_id: 'America',
              external_id: Faker::Alphanumeric.alphanumeric(number: 24),
              department_id: 'HR'
            }.merge(overrides)
          }
        ]
      end

      def generate_delete_user(overrides = {})
        [
          {
            type: "USER",
            data: {
              email: Faker::Internet.unique.email,
              external_id: Faker::Alphanumeric.alphanumeric(number: 24),
            }.merge(overrides)
          }
        ]
      end

      def create_existing_user_in_db(email: nil, external_id: nil)
        User.create!(
          email: email || Faker::Internet.unique.email,
          external_id: external_id || Faker::Alphanumeric.alphanumeric(number: 24),
          first_name: Faker::Name.first_name,
          last_name: Faker::Name.last_name
        )
      end

      def enqueue_user_creation(payload)
        Sidekiq::Testing.inline! do
          allow(CloudAdapter::Storage).to receive(:read).and_return(payload.to_json)
          Users::CloudSync::MessageHandler.perform_async(account_id: Account.current.id, msg_path: 'testpath')
        end
      end
    end
  end
end
