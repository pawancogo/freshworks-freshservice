# frozen_string_literal: true

class RecipeTemplateFieldsController < ApiApplicationController
  include RecipeTemplateConstants

  skip_before_action :load_object, :build_object, :verify_authenticity_token, :check_privilege
  before_action :validate_template_key
  before_action :set_primary_workspace

  def missing_fields
    template_fields = DEFAULT_TEMPLATE_FIELDS[params[:template_key].to_sym]

    missing_fields = template_fields.reject do |field|
      module_fields = Workspace.current.safe_send("#{field[:module_name]}_fields_from_cache")
      module_fields.any? { |existing_field| existing_field[:label] == field[:label] }
    end

    @response_data = missing_fields
    render '/response'
  end

  private

  def set_primary_workspace
    Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
  end

  def validate_template_key
    return if DEFAULT_TEMPLATE_FIELDS.key?(params[:template_key].to_sym)
    render_request_error(:invalid_template_key, 400)
  end
end
