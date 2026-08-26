# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Portal::Search < ApplicationService
  def initialize(params)
    @escaped_query = ActiveRecord::Base.sanitize_sql_like(params[:query])
  end

  def call
    filtered_portals
  end

  def filtered_portals
    case
    when current_account.features_included?(:multiple_portals)
      new_msp_portals
    when current_account.msp_enabled?
      legacy_msp_portals
    else
      esm_portals
    end
  end

  private

  def scoper
    @_scoper ||= begin
      case
      when current_account.features_included?(:multiple_portals)
        current_account.portals
                       .joins('LEFT JOIN workspace_shared_settings ON workspace_shared_settings.setting_id = portals.id AND workspace_shared_settings.account_id = portals.account_id')
                       .joins('LEFT JOIN workspaces ON workspaces.display_id = workspace_shared_settings.workspace_id AND workspaces.account_id = workspace_shared_settings.account_id')
                       .distinct
      when current_account.msp_enabled?
        current_account.portals.left_joins(:department)
      else
        current_account.portals
      end
    end
  end

  def esm_portals
    name_matches.or(url_matches)
  end

  def new_msp_portals
    name_matches.or(url_matches).or(workspace_matches)
  end

  def legacy_msp_portals
    esm_portals.or(department_matches)
  end

  def name_matches
    scoper.where('LOWER(portals.name) LIKE ?', "%#{@escaped_query.downcase}%")
  end

  def url_matches
    scoper.where('LOWER(portals.portal_url) LIKE ?', "%#{@escaped_query.downcase}%")
  end

  def department_matches
    scoper.where('LOWER(itil_departments.name) LIKE ?', "%#{@escaped_query.downcase}%")
  end

  def workspace_matches
    scoper.where('LOWER(workspaces.name) LIKE ?', "%#{@escaped_query.downcase}%")
  end
end
