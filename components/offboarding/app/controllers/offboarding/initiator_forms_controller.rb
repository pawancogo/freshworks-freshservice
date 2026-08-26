# frozen_string_literal: true
module Offboarding
  class InitiatorFormsController < Offboarding::ApplicationController
    include Admin::EmployeeOffboardingHelper
    include Constants

    skip_before_action :load_object, :build_object
    skip_before_action :check_privilege, only: [:show]

    before_action :validate_params, :toggle_forms, only: [:update]

    def show
      json_response
    end

    def update
      update_stakeholder_field
      update_flags
      update_eof_group
      if scoper.update_columns(form_data: scoper.form_data)
        scoper.clear_eof_groups
        json_response
      else
        @json_response = @actor_service&.errors.present? ? {errors: @actor_service.errors}.to_json : {error: "Failed to update scoper"}.to_json
        error_response
      end
    end

    private

    def scoper
      current_account.employee_offboarding_form
    end

    def validate_params
      base_params = Offboarding::InitiatorFormValidation.new(parse_params)
      render_custom_errors(base_params, true) unless base_params.valid?
    end

    def parse_params
      params[cname] = params[cname].permit(*BASE_INPUT_FIELDS)
      @eof__base_params ||= {'action': params[:action]}.with_indifferent_access.tap do |eof_param|
        BASE_INPUT_FIELDS.each do |elem|
          next if params[cname].dig(elem).nil?
          eof_param[elem] = params.dig(cname, elem)
        end
      end
    end

    def asset_scoper
      current_account.offboarding_asset_form
    end

    def software_scoper
      current_account.offboarding_software_form
    end

    def update_eof_group
      return parse_params unless parse_params.key?(:agent) && parse_params.key?(:requester)
      scoper.form_data[:groups] = { 'agent' => parse_params[:agent] || [], 'requester' => parse_params[:requester] || [] }
    end

    def update_flags
      (TICKET_CREATION_CONSTANTS + FORM_CONSTANTS).each do |mod|
        next if params[mod].nil? || params[mod].eql?(scoper.eof_ticket_flag(mod))
        scoper.update_eof_ticket_flag(mod, params[mod])
      end
    end

    def toggle_forms
      SCOPER_MAPPER.map do |k, v|
        form = send(v)
        next if params[k].nil? || form.active.eql?(params[k])
        form.update_columns(active: params[k])
      end
    end

    def update_stakeholder_field
      return true if params[:active_stakeholder_id] == scoper.form_data[:active_stakeholder_id]
      actor_service.update({modified_stakeholder_id: params[:active_stakeholder_id], name: active_stakeholder[:name], active_actor_id: active_stakeholder[:id]}) if active_stakeholder.present?
    end

    def active_stakeholder
      @active_stakeholder ||= asset_scoper.active_users.find { |actor| actor[:id] != INITIATOR }
    end

    def actor_service(actor_id = INITIATOR)
      @actor_service ||= Offboarding::ServiceObjects::Actor.call(form: scoper, params: {actor_id: actor_id})
    end

    def get_groups(emp_groups)
      groups = { agent: [], requester: [] }
      emp_groups.each do |mod, ids|
        mod_name = (mod == 'agent') ? :groups : :requester_groups
        groups[mod.to_sym] += current_account.safe_send("#{mod_name}").where(id: ids).pluck(:id, :name).each_with_object([]) { |arr, res| res.push({ id: arr[0], value: arr[1] }) }
      end
      groups
    end

    def json_response
      @json_response = { initiator_form_active: scoper.active,
                        asset_form_active: asset_scoper.active,
                        software_form_active: software_scoper.active,
                        asset_ticket_creation: scoper.eof_ticket_flag(:asset_ticket_creation),
                        software_ticket_creation: scoper.eof_ticket_flag(:software_ticket_creation),
                        active_stakeholder_id: scoper.eof_ticket_flag(:active_stakeholder_id),
                        groups: get_groups(current_account.offboarding_groups_from_cache),
                        waiting_requests: offboarding_requests.all_waiting.any? }.to_json
      success_response(response_code: :ok)
    end
  end
end
