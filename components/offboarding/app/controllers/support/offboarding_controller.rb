# frozen_string_literal: true
module Support
  class OffboardingController < SupportController
    include SupportOffboardingControllerMethods
    include Support::EmployeeOffboardingHelper
    include JwtUtil
    include OffboardingLookupHelper
    helper SupportTicketControllerMethods
    helper Support::TicketsHelper
    helper Support::EmployeeOffboardingHelper
    helper_method :requests_created_by

    before_action :offboarding_request_check?, only: [:assets, :softwares, :get_details, :submit_response]
    before_action :process_filter_params, only: :assets
    before_action :require_feature
    skip_before_action :require_feature, only: [:assets, :softwares, :get_details, :submit_response]
    before_action :require_enable, only: [:new, :create]
    before_action :set_default_actor, only: [:new, :show, :submit_response]
    before_action :load_stakeholder_actors, only: [:get_details]
    before_action :load_request, :check_owner, only: [:show, :cancel, :send_reminder, :update, :get_details, :submit_response]
    before_action :check_link_validity, only: [:get_details]
    before_action :redirect_for_inactive_actor, only: [:get_details], unless: -> { offboarding_asset_form.active_actor_ids.include?(params[:actor_id].to_i) }
    before_action :load_form, only: [:new, :show, :get_details]
    before_action :load_visible_initiator_fields, only: [:new]
    before_action :get_status, only: [:index, :fetch_requests]
    before_action :build_offboarding_request, only: [:create]
    before_action :parse_params, only: [:create, :update, :submit_response]
    before_action :load_request_details, :reminder_status, only: [:show]

    def index
      begin
        @time_zone = current_user.time_zone || Account.current.time_zone
        load_user_requests
        preload_lookup_fields(@offboarding_requests)
        respond_to do |format|
          format.html { set_portal_page :offboarding }
          format.json { render json: offboarding_requests_json }
        end
      rescue => e
        Rails.logger.error("Error in index support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def new
      set_portal_page :offboarding_new
    end

    def show
      begin
        if @offboarding_request.awaiting?
          set_portal_page :offboarding_view
        elsif @offboarding_request.cancelled?
          redirect_to support_offboarding_index_path
        else
          handle_other_status_path
        end
      rescue => e
        Rails.logger.error("Error in show support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def create
      begin
        if @offboarding_request.save
          flash[:notice] = t('support.employee_offboarding.flash_msg.req_success')
          redirect_to support_offboarding_path(@offboarding_request.reload)
        else
          flash[:notice] = t('support.employee_offboarding.flash_msg.req_failure')
          redirect_to new_support_offboarding_path
        end
      rescue => e
        Rails.logger.error("Error in create support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def send_reminder
      @offboarding_request.send_reminder(params[:actor].to_i)
      status_msg = I18n.t('support.employee_offboarding.index.reminder_sent')
      render json: {message: status_msg}
    end

    def cancel
      @offboarding_request.status = STATUS[:cancelled]
      if @offboarding_request.save
        flash[:notice] = t('support.employee_offboarding.flash_msg.cancel_req_success')
      else
        flash[:notice] = t('support.employee_offboarding.flash_msg.cancel_req_failure')
      end
      redirect_to support_offboarding_index_path
    end

    def fetch_requests
      load_user_requests
      preload_lookup_fields(@offboarding_requests)
      respond_to do |format|
        format.html do
          render partial: 'support/offboarding/offboarding_tickets_page'
        end
        format.js
      end
    end

    def update
      begin
        if @offboarding_request.save
          flash[:notice] = t('support.employee_offboarding.flash_msg.req_success')
          redirect_to support_offboarding_path(@offboarding_request.reload)
        else
          flash[:notice] = t('support.employee_offboarding.flash_msg.req_failure')
          redirect_to edit_support_offboarding_path
        end
      rescue => e
        Rails.logger.error("Error in update support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def get_details
      load_form
      construct_software_data if @offboarding_request.form_filled?(@software_form_actor)
      construct_asset_data if @offboarding_request.form_filled?(@asset_form_actor)
      construct_initiator_hash
      respond_to do |format|
        format.html do
          render partial: 'new_common_offboarding_form'
        end
      end
    end

    def submit_response
      if handle_response
        flash[:notice] = t('support.employee_offboarding.flash_msg.req_success')
      else
        flash[:notice] = t('support.employee_offboarding.flash_msg.req_failure')
      end
      redirect_to support_home_path
    end

    # private API
    def softwares
      # pagination code removed hence pagination for softwares is not handled in offboarding and taken as fast follower, expectedlimit holds < 20
      begin
        user = current_account.all_users.find_by(id: params[:user_id])
        head :not_found and return if user.blank?
        respond_to do |format|
          format.json do
            render json: Software::ApplicationBlueprint.render_as_hash(user.applications, { view: :installed_application, root: :applications })&.deep_stringify_keys!&.to_json
          end
        end
      rescue => e
        Rails.logger.error("Error in softwares api support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    # private API
    def assets
      # pagination code removed hence pagination for assets is not handled in offboarding and taken as fast follower, expectedlimit holds < 20
      begin
        config_items = user_assets
        total_entries = config_items&.pop || 0
        respond_to do |format|
          format.json do
            render json: { iTotalRecords: total_entries, iTotalDisplayRecords: total_entries, sEcho: params[:sEcho].to_i, aaData: config_items }.to_json
          end
        end
      rescue => e
        Rails.logger.error("Error in assets api support offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    private

    def handle_other_status_path
      if @offboarding_request.ticket.present?
        redirect_to support_ticket_path(@offboarding_request.ticket)
      else
        redirect_to support_offboarding_index_path
      end
    end

    def user_assets
      ci_items = []
      items = current_account.config_items.filter_records(params: params[:filter_params], filter: 'Cmdb::Filters::CustomAssetFilter')
      items.each { |ci| ci_items.push({ 'id' => ci.id, 'name' => ci.name }) }
      config_items = ci_items.deep_dup
      config_items << items.total_entries if items.respond_to?(:total_entries) && !items.total_entries.zero?
      config_items.flatten
    end

    def handle_response
      (@actor_id.eql?(INITIATOR) && @offboarding_request.clear_partially_filled(@actor_id)) || (!@offboarding_request.form_filled?(@actor_id) && @offboarding_request.set_actor_resp_status(@actor_id))
    end

    def process_filter_params
      params[:filter_params] = JSON.parse(params[:filter_params], symbolize_names: true)
      params[:filter_params].merge!({ data_hash: JSON.parse(params[:filter_params][:data_hash]) })
    end

    def check_link_validity
      if @offboarding_request.cancelled?
        render_with('form_message')
      elsif !can_view_form?
        render partial: 'public/approvals/token_expired', locals: {reason: 'no_permission'}
      end
    end

    def render_with(template, status = 'error')
      partial, layout = ["_new_common_onboarding_#{template}", 'onboarding/_public_onboarding']
      portal_name = " : #{current_portal.portal_name}"
      render template: "public/employee_onboarding/#{partial}", layout: layout, locals: { token_status: status, page_title: "#{t('helpdesk_title')}#{portal_name}", is_offboarding: true}
    end

    def can_view_form?
      actor_id = params[:actor_id]
      [@offboarding_request.delegatee_id(actor_id), @offboarding_request.actor_user_id(actor_id)].include?(current_user.id)
    end

    def require_enable
      return if current_account.employee_offboarding_form.active?
      flash[:notice] = t('support.employee_offboarding.flash_msg.new_req')
      redirect_to support_offboarding_index_path
    end

    def check_owner
      access_denied unless params[:actor_id].present? || current_user.admin_tasks || current_user.id.eql?(@offboarding_request.requester_id)
    end

    def offboarding_requests_json
      @offboarding_requests.as_blueprint(view: :support, meta: page_meta_v2(@offboarding_requests))
    end

    def valid_offboarding_requester?
      load_request
      access_denied and return if @offboarding_request.blank?
      return true if current_user.id.eql?(@offboarding_request.delegatee_id(params[:actor_id]))
      actor_id = (@offboarding_request.request_data[:actors].keys - [Offboarding::Constants::INITIATOR.to_s])&.first
      access_denied and return unless actor_id && current_user.id.eql?(@offboarding_request.request_data.dig(:actors, actor_id, 'value'))
    end

    def offboarding_request_check?
      access_denied and return unless logged_in? && current_account.features_included?(FeatureConstants::CMDB)
      access_denied and return if !current_user.offboarding_user? && params[:id].blank?
      return true if current_user.offboarding_user?
      valid_offboarding_requester?
    end

    def redirect_for_inactive_actor
      if @offboarding_request.form_filled?(params[:actor_id].to_i)
        render_with('form_message', 'success')
      else
        render_with('form_message')
      end
    end
  end
end
