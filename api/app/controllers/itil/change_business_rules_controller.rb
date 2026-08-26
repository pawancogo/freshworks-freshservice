# frozen_string_literal: true
class Itil::ChangeBusinessRulesController < Itil::BusinessRulesController
  private

  def requires_feature
    super
    render_request_error(:access_denied, 403) unless current_account.itil_enabled?
    render_request_error(:access_denied, 403) if current_account.business_agent_type_addon? && User.current.business_agent?
  end

  def scoper
    Workspace.current.safe_send(fetch_br_assoc).by_module(:change).order_by_position
  end

  def get_label(module_name)
    (module_name == 'current_entity') ? I18n.t('js_translations.business_rules.filter_component.change_current_entity') : I18n.t("js_translations.business_rules.filter_component.#{module_name}")
  end

  def filter_comp_fields
    Workspace.current.change_fields_from_cache(true).reject { |f| BLACKLISTED_CHANGE_FIELDS_TYPES.include?(f.field_type) } + Workspace.current.change_planning_fields_from_cache
  end

  def get_i18_path(field)
    (field.type == 'Itil::ChangeAnalysisField') ? 'change_planning_fields.fields' : 'change_fields.fields'
  end

  def alter_field_data(field, field_data)
    field_data[:type] = field.type if %w(Itil::ChangeField Itil::ChangeAnalysisField).include?(field&.type)
  end

  def fetch_meta_fields
    super << 'owner_id'
  end

  def add_association_fields
    add_agent_fields if params[:modules].include?('current_user')
  end

  def fields_data_for_mobile
    {}
  end

  def br_module_type
    :change
  end
end
