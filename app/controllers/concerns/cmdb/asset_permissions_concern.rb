# frozen_string_literal: true
module Cmdb
  module AssetPermissionsConcern
	extend ActiveSupport::Concern

	included do
   before_action :check_asset_privilege, only: [:create], if: ->  { full_cname.eql?('helpdesk_ticket') && (request.format.json? || request.format.nmobile?) } # TODO - Remove this condition to perform privilege check for other modules after validating
		before_action :set_permitted_cis_params, :only => [:create, :update, :attach_ci]
	end

	CNAME_TO_ATTRIBUTE_NAME = {
		"helpdesk_ticket" => "cmdb_requests_attributes",
		"itil_problem" => "cmdb_requests_attributes",
		"itil_change" => "cmdb_requests_attributes",
		"itil_release" => "cmdb_requests_attributes",
		"itil_schedule" => "cmdb_requests_attributes",
		"itil_project" => "cmdb_requests_attributes",
		"cmdb_contract" => "contract_items_attributes"
	}

  def check_asset_privilege
    attr_name = CNAME_TO_ATTRIBUTE_NAME[full_cname]
    return if params.dig(full_cname, attr_name, 'item_ids').blank? || current_user.privilege?(:view_ci)
    error_message = I18n.t('validation.attach_ci_permission_denied')
    respond_to do |format|
      format.nmobile { render json: {failure: true, errors: error_message}.to_json }
      format.json { render json: { error: true, message: error_message } }
    end
  end

  def set_permitted_cis_params
    attr_name = CNAME_TO_ATTRIBUTE_NAME[full_cname]
    return if full_cname.blank?
    item_ids = params[full_cname][attr_name]['item_ids'].split(',') if params.dig(full_cname, attr_name, 'item_ids').present?
    params[full_cname][attr_name]['item_ids'] = permissible_config_item_ids(item_ids) if item_ids.present?
  end

  private

  def permissible_config_item_ids(item_ids)
    current_account.config_items.permissible(current_user).where(id: item_ids).ids.join(',')
  end

  def full_cname
    @full_cname ||= begin
      full_cname = controller_path.gsub('/', '_').singularize
      full_cname.eql?('itil_ticket') ? 'helpdesk_ticket' : full_cname
    end
  end
  end
end