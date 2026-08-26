# frozen_string_literal: true
class EmployeeOnboarding::ActorsController < ApiApplicationController
  include Admin::EmployeeOnboardingHelper
  skip_before_action :load_object, :build_object
  before_action :valid_eob_setup?, only: [:show_form]
  after_action :data_will_change, except: [:index, :show_form]
  def index
     @json_response = { actors: scoper.actors_from_cache(true) }.to_json
     render '/json_response', status: response_code
  end

  def create
    if service.actor_create
      @json_response = { actor: scoper.actor_info(parse_params[:new_actor_id])}.to_json
      success_response(response_code: :created)
    else
      @json_response = {errors: service.errors}.to_json
      error_response
    end
  end

  def update
    if service.actor_update
      @json_response = {actor: scoper.actor_info(params[:id].to_i)}.to_json
      success_response(response_code: :created)
    else
      @json_response = service.service_form.errors.to_json
      error_response
    end
  end

  def destroy
    if validation?
       service(input_hash: destroy_params).actor_delete
       head 204
    else
       render_custom_errors(@actor_params, true)
    end
  end

  def show_form
    load_form
    @fields = fields_as_json
    @json_response = {fields: @fields}.to_json
    success_response
  end

  def update_form
    load_form
    validate_update_params
    if service(input_hash: form_update_params).form_update
      @json_response = { fields: fields_as_json(scoper.reload.actor_form(params[:id].to_i).active_fields) }.to_json # Need to change with internal value from service.rb  Bhooshiek
      success_response
    else
      @json_response = { errors: service.errors }.to_json
      error_response
    end
  end

  private

  def load_form # only the root level fields are available in this load_form
    @form = scoper.actor_form(params[:id].to_i)
  end

  def service(input_hash: create_update_params) # here the service call is done. Specify the default params needed to pass to the service here
    @service ||= ServiceObjects::EmployeeOnboarding::Actor.call(form: scoper, params: input_hash)
  end

  def validate_update_params # here the action controller params are altered in retrieve_parsed_params. Here we used json parse coz of deep_munge problem in rails
    @form_params = retrieve_parsed_params(JSON.parse(params[cname][:fields]), ServiceFormField) if params[cname][:fields]
    sanitize_dropdown_choices @form_params[:fields]
  end

  def customize_param(field_param)
    # To relax uniqueness across sections, mapping the field to the parent section scope.
    field_param[:field_class] = "#{@form.name}"
  end

    def parse_params
      @eob_actor_params ||= {'action': params[:action]}.with_indifferent_access.tap do |eob_params|
        ACTOR_INPUT_FIELDS.each do |elem|
          next if params.dig(cname, elem).nil?
          eob_params[elem] = params[cname][elem]
        end
        eob_params[:new_actor_id] = construct_id if params[:action].eql?('create')
        eob_params[:actor_id] = params[:id].to_i if (request.put? || request.get? || request.delete?) and params.key?(:id)
      end
    end

  def sanitize_dropdown_choices(fields)
    fields.each do |field|
      next unless dropdown?(field[:type])
      sanitize_dropdown_choices field[:fields] if field[:fields].present?
      field[:choices].map! do |choice|
        choice[:value] = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(choice[:value])).try(:gsub, /&amp;|&lt;|&gt;/, '&amp;' => '&', '&lt;' => '<', '&gt;' => '>')
        choice
      end
    end
  end

  def dropdown?(type)
    [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]].include?(type)
  end

  def construct_id
    scoper.form_data[:actors].present? ? scoper.form_data[:actors].count + 1 : 1
  end

  def params_validation
    custom_sanitize_params([:name])
    @actor_params ||= EmployeeOnboarding::ActorValidation.new(parse_params)
  end

  def validation?
    @valid ||= params_validation.valid?
  end

  def validate_params # name change should be affected
    render_custom_errors(@actor_params, true) unless validation?
  end
end
