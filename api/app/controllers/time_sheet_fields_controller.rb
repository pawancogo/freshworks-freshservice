# frozen_string_literal: true
class TimeSheetFieldsController < ApiApplicationController
  include FormService::ControllerMethods
  include FormServiceControllerMethods
  include GlobalOnlyModuleValidationConcern
  include DefaultLocaleConcern
  include TimeTracking::TimeEntryFormConcern

  skip_before_action :load_object, only: :update

  def index
    return render_tt_response(invoke_tt_service) if respond_with_tt_service?

    options = { view: view_name, root: :time_sheet_fields , meta: {} }
    options[:meta][:field_limit_by_type] = get_fields_count( active_fields.select { |field| !field.default }, scoper.class ) if private_api?
    render_view(blueprint, active_fields , 200 , options)
  end

  def update
    super
    CustomTranslate.mark_outdated!
  end

  private

  def scoper
    current_account.time_sheet_form
  end

  def active_fields
    scoper.active_fields
  end

  def blueprint
    Helpdesk::TimeSheetFormFieldBlueprint
  end

  def default_field_labels
    @result ||= Helpdesk::TimeSheetFormField::FIELD_NAME_TO_TRANSLATION.values.each_with_object([]) do |trans_key, result_arr|
      result_arr << I18n.t(trans_key)
    end
    @result.to_set
  end

  def update_form_meta
  end

  def feature_name
    :timesheets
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

  def view_name
    private_api? ? :private_api : :public_api
  end
end
