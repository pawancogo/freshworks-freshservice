# frozen_string_literal: true

module Ocs
  class UsersController < ::ApiUsersController
    include ActionController::DataStreaming
    include Helpdesk::Utils::LocaleMethods
    include Freshid::V2::HelperMethods

    skip_before_action :load_object
    before_action :validate_filter_params, only: [:export_agents, :export_requesters]
    before_action :validate_params, only: [:bulk_update]
    before_action :api_set_locale, only: [:export_agents, :export_requesters]

    # GET api/_/ocs/users/export-agents
    def export_agents
      agent_exporter = Export::Agent.new(agent_export_fields, nil)
      csv_string = agent_exporter.export_contact_details(params[:ids])
      send_csv(csv_string, 'agents')
    end

    # GET api/_/ocs/users/export-requesters
    def export_requesters
      customer_exporter = ::Export::Customer.new(requester_export_fields, nil, nil)
      csv_string = customer_exporter.export_contact_details(params[:ids])
      send_csv(csv_string, 'contacts')
    end

    # PUT api/_/ocs/users/bulk-update
    def bulk_update
      user_ids = params[cname][:users].map { |obj| obj[:id] }
      users = current_account.users.where(id: user_ids)
      @failed_ids = []
      @response_data = {}
      @response_data[:users] = params_hash(params[cname])[:users].each_with_object([]) do |obj, responses|
        user = users.find { |user| user.id == obj[:id] }
        validate_and_update_numbers(user, obj)
        responses << build_response(user)
      end
      render_bulk_update_response
    end

    private

    def feature_name
      :oncall_scheduling
    end

    def render_bulk_update_response
      render '/response', status: (@failed_ids.any? ? :multi_status : :ok)
    end

    def validate_filter_params
      render_request_error(:blank_user_ids, 400) && return if params[:ids].blank?
      params[:ids] = params[:ids].split(',')
    end

    def validate_params
      render_request_error(:invalid_request_body, 400) && return if params[cname].empty? || params[cname][:users].empty?
      params[cname].permit(users: [:id, :name, :email, :phone, :mobile])
    end

    def send_csv(string, type)
      send_data(string, type: 'text/csv; header=present; charset=utf-8', disposition: "attachment; filename=#{type}.csv")
    end

    def agent_export_fields
      agent_field_ids = [:first_name, :last_name, :phone, :mobile, :email, :occasional, :roles_scope]
      agent_field_ids.index_by { |field| I18n.t("export_data.agents.fields.#{field}") }
    end

    def requester_export_fields
      requester_field_ids = [:first_name, :last_name, :phone, :mobile, :email]
      requester_field_ids.index_by { |field| I18n.t("export_data.agents.fields.#{field}") }
    end

    def get_valid_number(number)
      TelephoneNumber.valid?(number) ? number : nil
    end

    def validate_and_update_numbers(user, user_params)
      valid_phone = get_valid_number(user_params[:phone])
      valid_mobile = get_valid_number(user_params[:mobile])
      valid_numbers = { phone: valid_phone, mobile: valid_mobile }.compact
      update_numbers(user, valid_numbers) if valid_numbers.any?
      user.errors.add(:phone, :invalid_number_provided) if valid_phone.nil?
      user.errors.add(:mobile, :invalid_number_provided) if valid_mobile.nil?
    end

    def update_numbers(user, user_params)
      if current_account.freshid_org_v2_enabled?
        UserUpdateService.new({ user_params: user_params, user_id: user.id }).call
        user.reload
      end
      user.update(user_params)
    end

    def build_response(user)
      view = :success
      if user.errors.any?
        @failed_ids << user.id
        view = :error
      end
      BulkResponseBlueprint.render_as_hash(user, { view: view, blueprint: { class: UserBlueprint, options: { view: :primary_contact_details } } })
    end
  end
end
