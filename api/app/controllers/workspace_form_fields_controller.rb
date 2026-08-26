# frozen_string_literal: true

class WorkspaceFormFieldsController < ApiApplicationController
  include FormService::ControllerMethods
  include FormServiceControllerMethods
  include DefaultLocaleConcern

  skip_before_action :load_object, only: :update

  def index
    options = { view: view_name, root: :workspace_form_fields }
    options[:meta] = { field_limit_by_type: get_fields_count( scoper.active_custom_fields, scoper.class ) } if private_api?
    fields = private_api? ? scoper.fields : scoper.active_fields.reject { |field| field.type == FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_section] }
    render_view(blueprint, fields, 200 , options)
  end

  def update
    super
  end

  def update_form_meta
    # Empty method. This method is called from update method in FormServiceControllerMethods on successful update to the Formserv.
    # Since we don't have anything to do after successful update, this method is left empty.
  end

  private

  def allowed_to_access?
    return true if super

    # We are allowing access to index even if the user doesn't have the `view_workspace` privilege, since the frontend needs to parse the fields.
    # Other modules like tickets, etc,. uses client data which needs to be parsed by the frontend.
    # This is to allow access to frontend alone and not to any other API calls.
    ember_or_native_mobile? && current_action?('index') && api_current_user.privilege?(:helpdesk_actions)
  end

  def scoper
    current_account.workspace_form_from_cache
  end

  def active_fields
    scoper.fields
  end

  def blueprint
    WorkspaceFormFieldBlueprint
  end

  def view_name
    private_api? ? :private_api : :public_api
  end

  # Returns a Set of translated labels for all default workspace form fields.
  # This is used to identify whether a duplicate field error is for a default field
  # or a custom field. The result is cached in an instance variable for performance.
  #
  # Default workspace fields include client information fields, email domain fields,
  # primary contact fields, and location fields. All these fields are organized within
  # their respective sections in the workspace form (e.g., "client_form_fields" section
  # contains "Name", "Description", "State" fields).
  #
  # @return [Set<String>] A set containing all translated default field labels
  #   (e.g., "Client name", "Description", "State", "Email Domain", etc.)
  #
  # @example
  #   default_field_labels
  #   # => #<Set: {"Client name", "Description", "State", "Email Domain",
  #   #           "Primary Contact First Name", "Location Name", ...}>
  #
  # @note The labels are translated based on the current locale (I18n.locale)
  # @see WorkspaceFormField::FIELD_NAME_LABEL_TRANSLATION
  def default_field_labels
    @result ||= WorkspaceFormField::FIELD_NAME_LABEL_TRANSLATION.values.each_with_object([]) do |trans_key, result_arr|
      result_arr << I18n.t(trans_key)
    end
    @result.to_set
  end
end
