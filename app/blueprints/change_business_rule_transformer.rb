# frozen_string_literal: true

class ChangeBusinessRuleTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BusinessRuleExportConcern

  def field_type(type = :change)
    if type.to_s == 'Itil::ChangeAnalysisField'
      :change_analysis
    else
      :change
    end
  end

  def fields_list
    Workspace.current.change_fields_with_planning
  end

  def field_module_type(field_type = :change)
    if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
      :UserFieldConfiguration
    elsif field_type.to_sym == :change_analysis
      :ChangeAnalysisFieldConfiguration
    else
      :ChangeFieldConfiguration
    end
  end

  def field_choice_module_type
    :ChangePicklistConfiguration
  end

  def nested_choice_module_type
    (nested_choice_type.present? && nested_choice_type.eql?('category')) ? 'ItilSharedPicklistConfiguration' : 'ChangePicklistConfiguration'
  end

  def fields_based_on_type(field_type = :change)
    field_type.eql?(:current_user) ? Account.current.contact_form.contact_fields_from_cache : Workspace.current.change_fields_with_planning
  end

  # Hook for source in case we support in future
  def transform_source_value(field_value)
  end

  def transform_status_value(field_value)
    status = Account.current.change_statuses.find_by(status_id: field_value)
    construct_dependency(status, field_value, :ChangeFieldStatusConfiguration)
  end

  def root_model(model)
    return Itil::ChangeField.category_field if model.class.eql?(Itil::SharedPicklistValue)
    model.respond_to?(:im_dependency_root) ? model.im_dependency_root : model
  end
end
