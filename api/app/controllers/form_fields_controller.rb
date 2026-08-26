# frozen_string_literal: true

class FormFieldsController < ApiApplicationController
  skip_before_action :load_object, :build_object, :verify_authenticity_token
  before_action :set_workspace, :permit_params, only: [:create]

  def create
    errors = []
    process_form_fields(errors)

    @response_data = errors.any? ? { errors: errors } : { message: 'success' }
    render '/response', status: errors.any? ? 400 : 200
  end

  private

  def set_workspace
    Workspace.find_by!(display_id: params[:workspace_id]).make_current
  end

  def permit_params
    params[cname].permit(%w[fields])
  end

  def process_form_fields(errors)
    workspace_id = Workspace.current.display_id

    params[cname][:fields].each do |field_hash|
      begin
        FormFieldService.new(field_hash, workspace_id).call
      rescue ActiveRecord::RecordNotUnique, InstanceManagement::Exceptions::NameTakenException
        errors << error_hash(field_hash, 'Field name already exists', :duplicate_field)
      rescue ActiveRecord::RecordInvalid => e
        errors << error_hash(field_hash, 'Fields limit reached', :fields_max_limit) if e.message.include?('Fields Limit reached')
      rescue
        errors << error_hash(field_hash, 'An unknown error occurred', :unknown_error)
      end
    end
  end

  def error_hash(field_hash, message, code)
    {
      field: field_hash['label'],
      message: message,
      code: code
    }
  end
end
