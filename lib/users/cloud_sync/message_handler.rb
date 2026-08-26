# frozen_string_literal: true
module Users
  module CloudSync
    class MessageHandler < BaseWorker
      sidekiq_options queue: :mkp_apps_discovery_data_processor, retry: 3

      def perform(args)
        begin
          Rails.logger.info "Users::CloudSync::MessageHandler ::::::::: initiate handler"
          initialize_message(args)
          return unless message.metadata.valid?
          process_payload
          push_sync_status
        rescue => ex
          Rails.logger.error("Errored while performing Jumpcloud message ::#{ex}")
        end
      end

      attr_reader :message, :payload_type, :action

      private

      def initialize_message(args)
        @message = Users::CloudSync::Message.new(read_s3_payload(args[:msg_path]))
        @payload_type = message.metadata.payload_type
        initialize_counters
      end

      def read_s3_payload(s3_path)
        JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket])).deep_symbolize_keys!
      end

      def initialize_counters
        @total_count = 0
        @success_count = 0
        @failure_count = 0
        @failed_users = []
      end

      def process_payload
        (payload_type == 'USER_DELETE') ? delete_users : sync_users
      end

      def delete_users
        message.payload.data.each do |entry|
          @total_count += 1
          user = User.find_by(external_id: entry[0][:data][:external_id])
          if user
            user.destroy
            @success_count += 1
          else
            capture_failure({ external_id: entry[0][:data][:id], email: entry[0][:data][:email] }, "User does not exist with the email address: #{entry[:data][:email]}")
          end
        end
      end

      def capture_failure(payload, error_message)
        @failure_count += 1
        @failed_users << {
          jumpcloud_id: payload[:external_id],
          email: payload[:email],
          name: payload[:first_name],
          error_message: error_message
        }
      end

      def sync_users
        @integration_group = fetch_integration_group
        message.payload.data.each do |entry|
          begin
            @total_count += 1
            process_external_id(entry[0][:data][:external_id])
            transformed_payload = transform_payload(entry[0][:data])
            @user ? update_user(transformed_payload) : create_user(transformed_payload)
          rescue => ex
            Rails.logger.error("Errored while processing user sync ::#{ex}")
          end
        end
      end

      def process_external_id(external_id)
        @user = User.find_by(external_id: RailsFullSanitizer.sanitize(external_id))
      end

      def transform_payload(entry)
        Users::CloudSync::TransformPayload.new(entry, @user).perform
      end

      def update_user(payload)
        return unless validate_payload(payload, Users::CloudSync::Validation::UpdatePayload)
        payload = Users::CloudSync::TransformPayload.new(payload, @user).transform_user_emails_attributes
        @user.departments = [Itil::Department.find(payload.delete(:department_id))] if payload[:department_id]
        @user = UserUpdateService.new({ user_params: payload, user_id: @user.id, update_via_api: true }).call
        @success_count += 1
      end

      def validate_payload(payload, validator_class)
        validation_result = message.payload.validate_with(payload, validator_class, @user)
        return true if validation_result == true
        capture_failure(payload, validation_result)
        false
      end

      def create_user(payload)
        return unless validate_payload(payload, Users::CloudSync::Validation::CreatePayload)
        payload = Users::CloudSync::TransformPayload.new(payload).transform_user_emails_attributes
        @user = UserCreateService.new({user_params: payload}).call
        @user.departments = [Itil::Department.find(payload[:department_id])] if payload[:department_id]
        Itil::RequesterGroupMapping.create!(requester_id: @user.id, account_id: Account.current.id, group_id: @integration_group.id)
        @success_count += 1
      end

      def fetch_integration_group
        group_name = message.metadata.sub_category.to_sym
        group_config = Users::CloudSync::Constants::APP_GROUP_MAPPING[group_name]

        group_scope = WorkspaceStrategies::Scoper::Base.new(
          mod: :requester_groups,
          workspace: Workspace.primary_workspace,
          include_global: true
        ).call

        group_scope.find_by(name: group_config[:name]) || begin
          group_scope.new(
            name: group_config[:name],
            description: group_config[:description],
            manual_addition: true
          ).tap(&:save!)
        end
      end

      def push_sync_status
        properties = message.metadata.instance_values.symbolize_keys.slice(
          :origin, :category, :sub_category, :action, :trace_id,
          :account_id, :payload_type, :job_id, :transaction_id
        )
        properties[:total_count] = @total_count
        properties[:success_count] = @success_count
        properties[:failure_count] = @failure_count
        properties[:failed_users] = @failed_users
        Rails.logger.info "Users::CloudSync::MessageHandler :::: failed_users ::::::::: #{@failed_users} "
        Rails.logger.info "Users::CloudSync::MessageHandler ::::: properties :::::::::#{properties}"
        Users::CloudSync::SyncStatus.push_sync_status(properties)
        Sidekiq.logger.error "User Sync Properties : #{properties}"
      end
    end
  end
end
