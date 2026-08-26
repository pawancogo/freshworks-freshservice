# frozen_string_literal: true

module StatusPage
  module Templates
    class TemplatesController < StatusPage::ApplicationController
      before_action :check_status_page_config
      skip_before_action :build_object, only: :preview
      skip_before_action :load_object, only: :preview

      def preview
        response = ProxyService.new(payload_data, endpoint, :POST, { host: status_page_host, run_as_user: current_user.id }).perform
        parsed_response = JSON.parse(response.body)
        render_data(parsed_response, status: response.code)
      end
    end
  end
end
