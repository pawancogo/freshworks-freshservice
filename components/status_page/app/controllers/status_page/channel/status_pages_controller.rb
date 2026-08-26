# frozen_string_literal: true

module StatusPage
  module Channel
    class StatusPagesController < StatusPage::ApplicationController
      include ::Channel::Internal::InternalServicesConcern

      # Adding this here to override the order of before actions defined in `StatusPage::ApplicationController`
      # This is required because we need to check if status page config exists before loading the object
      before_action :check_workspace_feature, :check_status_page_config, :load_object

      # `UpdateService.call` is used to update the status page configs
      # We are using `save!` in the service because we are not expecting this to throw any error
      # If it does, it should throw internal server error and it will be notified to us with 5xx alerts
      def update
        UpdateService.call(config: status_page_config, status_page_id: @item[:id], params: status_page_params)
        render_data({status_page: @item})
      end

      def destroy
        StatusPage::DestroyStatusPageService.call(config: status_page_config, status_page: @item)
        head :no_content
      end

      private

      def load_object
        @item = status_page_config_hash.dig(:status_pages).find { |status_page| status_page[:id] == params[:id].to_i }
        log_and_render_404 unless @item
      end

      def status_page_params
        @status_page_params ||= params.require(:status_page).permit(:name, :domain, :custom_domain)
      end

      def validate_params
        status_page_validation = StatusPageValidation.new(status_page_params, nil, true)
        render_errors(status_page_validation.errors, status_page_validation.error_options) unless status_page_validation.valid?(action)
      end

      # Setting this to return status_page_config_hash by default for endpoints that don't have status_page_id in params.
      def current_status_page
        status_page_config_hash
      end

      def admin_module
        true
      end
    end
  end
end
