# frozen_string_literal: true

module StatusPage
  module Migrations
    module Sync
      class ConfigsImportService < BaseService
        private

        attr_reader :status_page_configs

        def pre_migrate_setup
          @status_page_configs = reader.call(module_name: :status_page_configs, default_value: {})
        end

        def migrate
          raise StatusPage::Exceptions::ImportException.new('Invalid status page configs data', self.class.name) unless valid_data?

          append_status_page_to_config
        end

        def append_status_page_to_config
          Config.status_page = (Config.status_page_config(Workspace.current) || {}).tap do |config|
            config[:account_id] ||= status_page_configs['account_id']
            config[:status_pages] ||= []

            # Find existing status page by id and update, or add new one
            existing_index = config[:status_pages].find_index { |sp| sp[:id] == status_page_configs['id'] }
            if existing_index
              config[:status_pages][existing_index] = new_status_page_config
            else
              config[:status_pages] << new_status_page_config
            end

            config[:workspace] = Workspace.current
          end
        end

        def new_status_page_config
          {
            id: status_page_configs['id'],
            name: status_page_configs['name'],
            domain: status_page_configs['domain'],
            custom_domain: status_page_configs['custom_domain']
          }
        end

        def valid_data?
          EXPECTED_CONFIGS.all? { |config| status_page_configs.key?(config) }
        end

        def ensure_migrate_cleanup; end

        EXPECTED_CONFIGS = %w(id name domain custom_domain).freeze
        private_constant :EXPECTED_CONFIGS
      end
    end
  end
end
