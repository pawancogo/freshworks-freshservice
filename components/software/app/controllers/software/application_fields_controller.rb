# frozen_string_literal: true
class Software::ApplicationFieldsController < Software::ApplicationController
  include FormService::ControllerMethods
  include FormServiceControllerMethods
  include DefaultLocaleConcern
  include GlobalOnlyModuleValidationConcern

  skip_before_action :load_object, only: :update

  SAM_DEFAULT_FIELD_NAMES = %w(name description status application_type manufacturer_id category_id user_id notes).deep_freeze

  def index
    render_view(blueprint, active_fields , 200 , { view: :application_private_api, root: :application_fields })
  end

  private

  def admin_module
    true
  end

  def scoper
    current_account.cmdb_application_form
  end

  def active_fields
    scoper.active_fields
  end

  def blueprint
    Software::FormFieldBlueprint
  end

  def default_field_labels
    @result ||= SAM_DEFAULT_FIELD_NAMES.each_with_object([]) do |field_name, result_arr|
      result_arr << I18n.t("itil.application_fields.default_fields.#{field_name}")
    end
    @result.to_set
  end

  def update_form_meta
    scoper.reload
  end

  def feature_name
    :cmdb
  end

  def customize_param_hook( field_param)
    if (field_param[:name].nil? && field_param[:label].parameterize('_').blank?) || field_param[:name] == 'cf_'
      field_param[:name] = "cf_#{(Time.now.to_f * 1000000).to_i.to_s}"
    end
    return unless field_param[:default] && default_field_labels.include?(field_param[:label]) && field_param[:action] == 'delete' # double checking to avoid injection
    field_param[:deleted] = false # we are not allowing to delete default fields
    field_param[:action] = 'update'
  end

  def customize_name_hook( field_param )
  end

  def set_locale
    super if Current.private_api?
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end
end
