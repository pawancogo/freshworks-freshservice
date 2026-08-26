module Catalog::ItemApiMethods
  include ApiBrRequestItemHelper
  include FormService::Formula::ExpressionHelper

  def strip_validation_keys_from_field_options!(opts)
    return if opts.blank?

    keys = Catalog::CustomValidationFieldValidator::CUSTOM_VALIDATION_KEYS
    keys.each { |key| opts.delete(key) }
  end

  def strip_validation_keys_from_fields!(fields)
    return if fields.blank?
    fields.each do |field|
      opts = field['field_options'] || field[:field_options]
      strip_validation_keys_from_field_options!(opts)
      nested = field['fields'] || field[:fields]
      strip_validation_keys_from_fields!(nested)
    end
  end

  def process_section_fields_validation_keys(field)
    sections = field['sections'] || field[:sections]
    return unless sections.is_a?(Array)
    sections.each do |section|
      strip_validation_keys_from_fields!(section['fields'])
    end
  end

  private

  def load_requester
    if params.key?(:requester_email)
      @requester ||= UserEmail.user_for_email(params[:requester_email])
      unless @requester
        render :json => {:status => false, :error_code => 400, :errors => I18n.t("catalog.category.invalid_requester")}
      end  
    end
  end

  def validate_and_load_requester
  	load_requester
 	  @requester = nil if @requester && @requester.agent?
  end

  def visible_items
    @requester ? item_scoper.visible.visible_to_user(@requester) : item_scoper
  end

  def item_scoper
    workspace_ids = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('access_to_workspace?') ? Workspace.fetch_accessible_workspace_ids : [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    (@category || current_account).catalog_items.where(workspace_id: workspace_ids).active
  end

  def verify_item_permission
    if @requester.try(:customer?) && @item.group_visibilities.present? && (@item.group_visibilities.map(&:group_id) & @requester.requester_group_ids).blank?
      render :json => {:status => false, :error_code => 400, :errors => I18n.t("catalog.item.access_denied")}
    end
  end

  def has_lookup_fields?
    params[:catalog_item][:fields].each do |field|
      return true if lookup? field
      isSection = field.dig(:field_options,:isSection)
      if isSection
        field[:fields].each do |child_field|
          return true if lookup? child_field
        end
      end
    end
    false
  end

  def lookup? field
    Catalog::ItemFormField.lookup_field_check(field[:type])
  end

  def preview_mode?
    params[:preview].present? && params[:language].present?
  end

  def set_preview_context
    Catalog::MultiLingual::ItemTranslation.preload_translations_excluding_fields(@all_items, params[:language])
    @category_context = Catalog::MultiLingual::CategoryTranslation.new(current_workspace.display_id, language: params[:language])
  end

  def validate_preview_language
    render_404 unless Language.all_codes.include?(params[:language])
  end

  def construct_applicable_to_workspace_id(workspace_id, restrict_access = false)
    return construct_restricted_workspace_ids(workspace_id) if Account.current.msp_account_with_client_acl? && restrict_access && User.current&.agent?

    return [] if workspace_id.blank?
    return Account.current.workspaces.all_workspaces.map(&:display_id) if workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    [workspace_id.to_i, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
  end

  def construct_restricted_workspace_ids(workspace_id)
    permissible_workspace_ids = WorkspaceStrategies::Helpers::User.fetch('permissible_workspace_ids', User.current)
    return [0] if permissible_workspace_ids.blank?
    return [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] if workspace_id.blank?

    workspace_id = workspace_id.to_i
    return [-1] if workspace_id == -1

    workspace_ids = workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? Account.current.workspaces.all_workspaces.map(&:display_id) : Array.wrap(workspace_id).compact
    accessible_workspace_ids = permissible_workspace_ids.intersection(workspace_ids)
    accessible_workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def field_feature_unsupported?(field)
    case
    when rich_text_field?(field)
      !rich_text_field_supported?
    when attachment_field?(field) || formula_field?(field)
      !formula_or_attachment_field_supported?
    else
      false
    end
  end

  def rich_text_field?(field)
    field['type'] == ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
  end

  def custom_rich_text_field?(field)
    field_type_val = field['field_type'] || field[:field_type]
    field_type_val.to_s == FormService::Constants::CUSTOM_RICH_TEXT_FIELD_TYPE
  end

  def rich_text_field_supported?
    ::Account.current.features_included?(:rte_fields) && ::Account.current.itsm_sr_new_fields? && ::Account.current.support_v2?
  end

  def attachment_field?(field)
    field['type'] == ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
  end

  def formula_field?(field)
    field.dig('field_options', 'formula') == 'true'
  end

  def formula_or_attachment_field_supported?
    ::Account.current.features_included?(:formula_attachment_fields) && ::Account.current.itsm_sr_new_fields? && ::Account.current.support_v2?
  end

  def strip_account_id_suffix(field_name)
    suffix = "_#{account_id}"
    field_name.end_with?(suffix) ? field_name.chomp(suffix) : field_name
  end

  def custom_validation_enabled?
    Account.current.service_catalog_custom_validation?
  end

  def field_validation_enabled?(field)
    custom_validation_enabled? && field['field_options']&.[]('validation_constraint').present?
  end
end
