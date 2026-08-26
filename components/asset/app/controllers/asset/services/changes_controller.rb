# frozen_string_literal: true

module Asset
  module Services
    class ChangesController < Change::ChangesController
      prepend_before_action :set_default_type, only: :index
      skip_before_action :load_object, :validate_filter_params, only: :index
      before_action :load_parent, :sanitize_params, :validate_filter, only: :index

      def index
        filtered_index
      end

      private

      def load_parent
        @service = current_account.config_items.services.find_by(display_id: params[:id])
        log_and_render_404 and return unless @service
      end

      # This is required as most of the functions inside changes_controller and its modules uses params[:type]
      def set_default_type
        params[:type] = controller_name.singularize.upcase
      end

      def fetch_tickets
        params[:filter_name].eql?('unresolved') ? @service.service_impacted_changes.unresolved : @service.service_impacted_changes
      end

      def validate_filter
        # TODO: this has to be changed once ember api is merged.
        params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *[:filter_name, :wf_order, :wf_order_type, :list_headers, :only, :include, :id, :type, :data_hash, :workspace_id])
        @filter = Service::ChangeFilterParamValidation.new(params)
        render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
      end

      def filter_type
        ::Cmdb::Filters::Service::ChangeFilter
      end

      def build_response_meta(options = {})
        @response_data = blue_print.render_as_hash(@items, view: :service_association, root: :changes)
        add_list_headers
        pagy_obj = defined?(@pagy) ? @pagy : @es_filter_obj
        @response_data[:meta] = {}
        @response_data[:meta][:offset] = pagy_obj.offset
        @response_data[:meta][:has_next] = pagy_obj.next.present?
      end

      def sanitize_params
        ParamsHelper.assign_and_clean_params({name: :filter_name, query_hash: :data_hash, order_by: :wf_order, order_type: :wf_order_type }, params)
      end

      def filters_v2?
        false
      end
    end
  end
end
