class ApiContactFieldsController < ApiApplicationController
  include ContactFieldsConcern
  include DefaultLocaleConcern
  skip_before_action :load_object, only: :meta

  before_action :validate_url_params, only: [:index]

  def index
    sideload_associations if @include_validation.include_array.present?
    include_user_field_data = @include_validation.include_array&.include?('user_field_groups')
    @json_response = contact_fields_list(private_api? ? :private_api : :basic, include_user_field_data)
    render '/json_response'
  end

  def meta
    @json_response = { department_field_required: department_field_required_for_agent? }.to_json
    render '/json_response'
  end

  private

    def validate_filter_params
      # This method has been overridden to avoid validating pagination options.
    end

    def scoper
      current_account.contact_form.contact_fields
    end

    def department_field_required_for_agent?
      scoper.detect { |cf| cf.name.eql?('department') }&.required_for_agent?
    end

    def validate_url_params
      allowed_include = ::ContactConstants::ALLOWED_INCLUDE_PARAMS
      @include_validation = ApiIncludeValidation.new(params, allowed_include)
      render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
    end

    def sideload_associations
      @include_validation.include_array.each { |_association| increment_api_credit_by(1) }
    end
end
