# frozen_string_literal: true
module DevopsPlatform
  module Public
    class CredentialService
      attr_reader :action, :credential_data_decrypted, :credential

      class << self
        def set_credential_data(value)
          RequestStore.store[:credential_data] = value
       end

        def get_credential_data
          RequestStore.fetch(:credential_data).dig('credentials')
        end
      end

      def initialize(action, credential)
        @action = action
        @credential = credential
        @credential_data_decrypted = credential.credential_data_decrypted.dig('credentials')
      end

      def execute_devops_credentials_sync
        return unless devops_credential?(app_name) && credential_value_updated?(app_name)
        SidekiqWorker.enqueue(DevopsPlatform::CredentialsWorker, construct_args(app_name, devops_action))
      end

      private

      def devops_credential?(app_name)
        Itil::CredentialsConstants::DEVOPS_APP_NAME.include?(app_name)
      end

      def app_name
        self.class.get_credential_data['app_name']
      end

      def devops_action
        return action unless action == DevopsPlatform::Public::Constants::DESTROY_ACTION || credentials_data_changed?('app_name')
        DevopsPlatform::Public::Constants::DESTROY_ACTION
      end

      def credential_value_updated?(app_name)
        return true if action == DevopsPlatform::Public::Constants::DESTROY_ACTION
        DevopsPlatform::Public::Constants::DEVOPS_APPS_AUTH_MAPPING[app_name].any? { |key| credentials_data_changed?(key) }
      end

      def credentials_data_changed?(key)
        stored_credentials = self.class.get_credential_data
        credential_data_decrypted[key] != stored_credentials[key]
      end

      def construct_args(app_name, action)
        {}.tap do |args|
          args[:app_name] = app_name
          args[:credential_id] = credential.id
          args[:version] = Time.now.to_i
          args[:action] = action
        end
      end
    end
  end
end
