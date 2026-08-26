# frozen_string_literal: true

module MigrationService
  module TestBed
    class ImportManager
      def initialize(config, domain, cloned_instance)
        @domain = domain
        @config = config
        @cloned_instance = cloned_instance
      end

      def create_clone_account
        signup_params = {
          user_email: "bhuvanesh.gopal@freshworks.com",
          user_name: "Bhuvanesh",
          account_name: @domain.camelize,
          account_domain: @domain,
          locale: @config[:locale],
          cloned_instance_id: @cloned_instance.id
        }

        prod_account_params = {
          single_workspace_mode: @config[:single_workspace_mode],
          time_zone: @config[:time_zone]
        }

        @new_account = nil
        Sharding.select_latest_shard do
          signup = Signup.new(signup_params)
          signup.account.cloned_account = true
          signup.account.multi_ws_source_account = !prod_account_params[:single_workspace_mode]
          signup.instance_variable_set(:@time_zone, prod_account_params[:time_zone])
          signup.save!
          @new_account = signup.account
        end

        @new_account
      end

      def import
        Account.current.cloned_account = true

        MigrationService::TestBed::Importer.new(
          @config[:config_set_info].slice(:source_account_id, :export_config_set_id, :config_set_path, :config_set_name, :config_set_description, :workspace_api_name)
        ).perform_with_retry
      end

      def update_export_info(hsh)
        @config[:config_set_info].merge!(hsh)
      end
    end
  end
end
