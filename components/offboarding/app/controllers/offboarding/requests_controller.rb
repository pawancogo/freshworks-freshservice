# frozen_string_literal: true

module Offboarding
  class RequestsController < Offboarding::ApplicationController
    include Offboarding::TableViewMethods
    include ::Helpdesk::Utils::LocaleMethods
    include ::PersonalisedColumnsViewConcern
    include ::TpcrHelperMethods
    include Offboarding::OffboardingListMethods
    include Offboarding::FilterableFieldsHelper
    include Offboarding::RequestActionHelper
    include Offboarding::Constants
    include OffboardingLookupHelper

    helper_method :sanitize_data

    decorate_views
    around_replica_for(actions: %i[index])

    before_action :api_set_locale, only: [:index, :api_form_fields, :send_reminder, :cancel, :close, :close_multiple, :cancel_multiple]
    before_action :require_feature
    before_action :sanitize_params_for_ember, only: [:index]
    before_action :load_personalised_columns, if: -> { current_action?('filtered_index') || private_index_action? }
    before_action :load_sort_order, :load_offboarding_request_filter, only: [:index], if: -> { (private_index_action? && !ember_custom_search?) || !custom_search? }
    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:index, :set_view_preference, :api_form_fields, :send_reminder, :cancel, :close, :cancel_multiple, :close_multiple]
    before_action :sanitize_view_pref_params, only: [:set_view_preference]
    before_action :load_request, only: [:send_reminder, :cancel, :close]
    before_action :check_owner, only: [:send_reminder]
    before_action :load_objects_for, only: [:close_multiple, :cancel_multiple]
    def index
      count_only? ? fetch_count_from_es : render_private_api_index
    end

    def send_reminder
      status_msg = ''
      @offboarding_request.send_reminder(params[:actor].to_i)
      status_msg = I18n.t('support.employee_offboarding.index.reminder_sent')
      @response_data = { message: status_msg}
      render '/response'
    end

    def cancel
      ticket_id, _, error_set = update_eof_request_status(@offboarding_request, STATUS[:cancelled])
      @response_data = transform_error_message(error_set)
      return render '/response', status: :unprocessable_entity if @response_data[:errors].present?
      enqueue_ticket_delete_worker(ticket_id)
      active_child_tickets = preload_active_child_tickets_data([@offboarding_request])
      closed_child_tickets = preload_closed_child_tickets_data([@offboarding_request])
      render_view(blue_print, @offboarding_request, :ok, view: :table_ui_private, root: :offboarding_requests, active_child_tickets: active_child_tickets, closed_child_tickets: closed_child_tickets)
    end

    def close
      ticket_id, _, error_set = update_eof_request_status(@offboarding_request, STATUS[:closed])
      @response_data = transform_error_message(error_set)
      return render '/response', status: :unprocessable_entity if @response_data[:errors].present?
      enqueue_ticket_close_worker(ticket_id)
      active_child_tickets = preload_active_child_tickets_data([@offboarding_request])
      closed_child_tickets = preload_closed_child_tickets_data([@offboarding_request])
      render_view(blue_print, @offboarding_request, :ok, view: :table_ui_private, root: :offboarding_requests, active_child_tickets: active_child_tickets, closed_child_tickets: closed_child_tickets)
    end

    def cancel_multiple
      ticket_ids, failed_ids, error_set = [], [], []
      @offboarding_requests.each do |offboarding_request|
        update_results = update_eof_request_status(offboarding_request, STATUS[:cancelled])
        ticket_ids << update_results[0]
        failed_ids << update_results[1]
        error_set += update_results[2]
      end
      enqueue_ticket_delete_worker(ticket_ids.compact)
      render_bulk_action_response({failed_ids: failed_ids.compact, error_set: error_set})
    end

    def close_multiple
      ticket_ids, failed_ids, error_set = [], [], []
      @offboarding_requests.each do |offboarding_request|
        update_results = update_eof_request_status(offboarding_request, STATUS[:closed])
        ticket_ids << update_results[0]
        failed_ids << update_results[1]
        error_set += update_results[2]
      end
      enqueue_ticket_close_worker(ticket_ids.compact)
      render_bulk_action_response({failed_ids: failed_ids.compact, error_set: error_set})
    end

    def load_objects_for
      @offboarding_requests = scoper.where(display_id: params[:ids])
    end

    def scoper
      Account.current.offboarding_requests
    end

    def fetch_count_from_es
      items_count = fetch_data_for_table_ui
      meta = { count: items_count }
      @response_data = { offboarding_requests: [], meta: meta }
      render '/response'
    end

    def render_private_api_index
      @selected_columns = @personalised_columns_view ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
      fetch_data_for_table_ui
      meta = { offset: @pagy.offset, has_next: @pagy.next.present? }
      preload_lookup_fields(@items)
      active_child_tickets = preload_active_child_tickets_data(@items)
      closed_child_tickets = preload_closed_child_tickets_data(@items)
      render_view(blue_print, @items, :ok, view: :table_ui_private, root: :offboarding_requests, active_child_tickets: active_child_tickets, closed_child_tickets: closed_child_tickets, include: params[:include], meta: meta)
    end

    def sanitize_params_for_ember
      params[:include] = params[:include].split(',').map!(&:strip) if params[:include]
      return unless private_api? && ember_view?
      if params[:query_hash].present?
        system_format = Offboarding::OffboardingFilterQueryHash.new(JSON.parse(params[:query_hash]), current_context).to_system_format
        params[:query_hash] = system_format.to_json
      end
      ParamsHelper.assign_and_clean_params({
        query_hash: :data_hash,
        filter: :filter_name,
        order_type: :wf_order_type,
        order_by: :wf_order
      }, params)
    end

    def private_index_action?
      @private_index_call ||= private_api? && index? && ember_view? && !is_native_mobile?
    end

    def set_view_preference
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { offboarding_request_ui_preference: @preference }))
      head :no_content
    end

    def api_form_fields
      @response_data = { offboarding_request_fields: format_filterable_fields }
      render '/response'
    end

    def validate_filter_params
      permitted_params = Offboarding::ApiOffboardingConstants::INDEX_FIELDS
      params.permit(*permitted_params, *ApiConstants::DEFAULT_INDEX_FIELDS)
      @filter = Offboarding::RequestFilterValidation.new(params, nil, string_request_params?)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    private

    # Activity Center - To do
    # Remove this method once the ACL is implemented for offboarding activity center
    def allowed_to_access?
      return (any_workspace_privilege?(:view_all_offboarding_requests) || current_user&.offboarding_user? || current_user&.privilege?(:admin_tasks))
    end

    def any_workspace_privilege?(privilege)
      current_user&.user_workspaces(privilege).present?
    end

    def sanitize_view_pref_params
      @preference = params.delete(:view_preference)&.to_sym
      render_request_error(:bad_request, 400) unless Offboarding::ApiOffboardingConstants::VIEW_PREFERENCES.include?(@preference)
    end

    def cname
      @cname ||= 'offboarding_request'
    end

    def blue_print
      Offboarding::RequestsBlueprint
    end

    def ember_view?
      true
    end

    def table_name
      'offboarding_requests'
    end

    def fetch_tickets
      requests = current_account.offboarding_requests
      requests = (any_workspace_privilege?(:view_all_offboarding_requests) || current_user.privilege?(:admin_tasks)) ? requests : requests.where(requester_id: current_user.id)
      requests.includes(:actor_data)
    end

    def decorate_objects
      return if index?
      super
    end

    def load_request
      @offboarding_request ||= scoper.find_by!(display_id: params[:id])
    end

    def check_owner
      access_denied unless current_user.admin_tasks || (@offboarding_request.requester_id == current_user.id) || any_workspace_privilege?(:view_all_offboarding_requests)
    end

    def default_table_ui_columns
      Offboarding::ApiOffboardingConstants.table_ui_columns
    end

    def load_sort_order
      allowed_sort_fields = Offboarding::Filter.sort_field_options.map { |sort_field| sort_field[1].to_s }
      params[:wf_order] = allowed_sort_fields.include?(params[:wf_order]) ? params[:wf_order] : Offboarding::Filter::DEFAULT_SORT
      params[:wf_order_type] = Offboarding::Filter::SORT_ORDER_FIELDS_BY_KEY.fetch(params[:wf_order_type]&.to_sym, Offboarding::Filter::DEFAULT_SORT_ORDER)
    end

    def current_context
      @current_context ||= Account.current
    end
  end
end
