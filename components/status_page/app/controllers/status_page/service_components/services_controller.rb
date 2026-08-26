# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    class ServicesController < ::StatusPage::ApplicationController
      skip_before_action :build_object, :load_object, only: [:publishable_services, :publishable_itam_services]
      def publishable_services
        render_data(empty_response, status: 200) and return if fetch_services.blank?
        response = ::StatusPage::ProxyService.new(payload_data, publishable_services_endpoint, :POST, { host: status_page_host, run_as_user: current_user.id }).perform
        response_handler(response)
      end

      def publishable_itam_services
        render_data(empty_response, status: 200) and return if fetch_services.blank?
        response = ::StatusPage::ProxyService.new(payload_data, publishable_itam_services_endpoint, :POST, { host: status_page_host, run_as_user: current_user.id }).perform
        response_handler(response)
      end

      def fetch_services
        Account.current.itam_powered_from_device42? ? itam_service_component_identifiers : service_component_identifiers
      end

      private

      def publishable_services_endpoint
        ::StatusPage::Constants::ENDPOINTS[:service_intersection][:collection]
      end

      def publishable_itam_services_endpoint
        ::StatusPage::Constants::ENDPOINTS[:itam_services_intersection][:collection]
      end

      def service_component_identifiers
        []
      end

      def payload_data
        {
            service_ids: fetch_services
        }
      end

      def empty_response
        is_itam = Account.current.itam_powered_from_device42?
        {
          service_components: is_itam ? [] : { ids: service_component_identifiers }
        }
      end

      def response_handler(response)
        parsed_response = ::JSON.parse(response.body)
        render_data(parsed_response, status: response.code)
      end
    end
  end
end
