# frozen_string_literal: true
module Offboarding
  class BaseActorsController < Offboarding::ApplicationController
    include Admin::EmployeeOffboardingHelper
    skip_before_action :load_object, :build_object

    before_action :valid_eof_setup?, only: [:show]

    def index
      @json_response = ActorBlueprint.render_as_hash(scoper, { view: :basic })
      @json_response = @json_response.deep_stringify_keys!.to_json
      render '/json_response', status: response_code
    end

    def create
      if actor_service.create(create_update_params)
        form_meta_response(parse_params[:new_actor_id], :created)
      else
        @json_response = {errors: actor_service.errors}.to_json
        error_response
      end
    end

    def destroy
      if validation?
        actor_service(input_hash: destroy_params).delete
        head :no_content
      else
        render_custom_errors(@actor_params, true)
      end
    end

    def show
      form_meta_response(parse_params[:actor_id])
    end

    def update
      load_form
      validate_update_params
      if actor_service.update(create_update_params)
        form_meta_response(parse_params[:actor_id])
      else
        @json_response = { errors: actor_service.errors }.to_json
        error_response
      end
    end

    private

    def load_form # only the root level fields are available in this load_form
      @form = scoper.actor_form(params[:id].to_i)
    end

    def actor_service(input_hash: {}) # here the service call is done. Specify the default params needed to pass to the service here
      actor_id = input_hash[:actor_id] || parse_params[:new_actor_id] || destroy_params[:actor_id]
      @actor_service ||= Offboarding::ServiceObjects::Actor.call(form: scoper, params: {actor_id: actor_id})
    end

    def validate_update_params
      @form_params = retrieve_parsed_params(JSON.parse(params[:fields]), ServiceFormField) if params[:fields]
    end

    def customize_name_hook(field_param)
      # skip setting name to nil
    end

    def customize_param(field_param)
      # To relax uniqueness across sections, mapping the field to the parent section scope.
      field_param[:field_class] = "#{@form.name}"
    end

    def parse_params
      @eoff_actor_params ||= { 'action': params[:action] }.with_indifferent_access.tap { |eoff_params| actor_params(eoff_params) }
    end

    def actor_params(eoff_params)
      ACTOR_INPUT_FIELDS.each { |elem|  eoff_params[elem] = [:visible_initiator_fields, :software_statuses].include?(elem) ? JSON.parse(params[elem]) : params[elem] if params.dig(elem).present? }
      eoff_params[:new_actor_id] = construct_id if params[:action].eql?('create')
      eoff_params[:actor_id] = params[:id].to_i if eoff_params[:new_actor_id].blank?
      eoff_params
    end

    def construct_id
      scoper.form_data[:actors].present? ? scoper.form_data[:actors].count + 1 : 1
    end

    def params_validation
      custom_sanitize_params([:name])
      @actor_params ||= Offboarding::ActorValidation.new(parse_params.merge(form: scoper), params)
    end

    def validation?
      @valid ||= params_validation.valid?
    end

    def validate_params # name change should be affected
      render_custom_errors(@actor_params, true) unless validation?
    end

    def form_meta_response(actor_id, response_code = :ok)
      # scoper.reload
      @json_response = ActorBlueprint.render_as_hash(scoper, { view: :form_meta, actor_id: actor_id })
      load_form
      @json_response[:fields] = fields_as_json
      @json_response = @json_response.deep_stringify_keys!.to_json
      success_response(response_code: response_code)
    end
  end
end
