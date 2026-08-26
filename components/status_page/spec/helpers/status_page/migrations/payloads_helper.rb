# frozen_string_literal: true

module StatusPage
  module Migrations
    module PayloadsHelper
      private

      def status_page_configs_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/status_page_configs.json.erb')
      end

      def construct_payload(file_location)
        template_path = Rails.root.join(file_location)
        template = File.read(template_path)
        renderer = ERB.new(template)
        JSON.parse(renderer.result)
      end

      def agents_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/agents.json.erb')
      end

      def services_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/services.json.erb')
      end

      def incidents_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/incidents.json.erb')
      end

      def incident_updates_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/incident_updates.json.erb')
      end

      def maintenances_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/maintenances.json.erb')
      end

      def canned_responses_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/canned_responses.json.erb')
      end

      def email_configuration_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/email_configuration.json.erb')
      end

      def maintenance_updates_json
        construct_payload('components/status_page/spec/helpers/status_page/migrations/maintenance_updates.json.erb')
      end
    end
  end
end
