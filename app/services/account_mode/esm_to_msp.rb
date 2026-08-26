# frozen_string_literal: true

module AccountMode
  class EsmToMsp < ApplicationService
    include AccountMode::PortalLoginConfigHelper
    include AccountMode::AccountModeHelper

    def initialize(account)
      @account = account
    end

    attr_reader :account

    def precheck
      return build_esm_to_msp_validation_response(applicable: false) unless account.multiple_portals_itsm_enabled?
      solution_categories_to_review = compute_solution_folder_portal_visibility
      portals_to_review = compute_portal_login_config
      build_esm_to_msp_validation_response(applicable: true, portals_to_review: portals_to_review, solution_categories_to_review: solution_categories_to_review)
    end

    def call
      account.make_current
      return unless account.multiple_portals_feature_enabled?
      setup_msp_portal
      migrate_solution_folder_visibility_to_portal_category
    end

    private

    def compute_solution_folder_portal_visibility
      return [] unless account.multiple_portals_itsm_enabled?
      list = []
      account.solution_categories.find_each do |category|
        roots = ordered_root_folders_for_portal_visibility(category)
        next if roots.empty?
        next if roots.map { |f| portal_visibility_signature_for_itsm(f) }.uniq.size <= 1
        list << { id: category.id, name: category.name }
      end
      list
    end

    def ordered_root_folders_for_portal_visibility(category)
      roots = category.folders.roots.order(:position).to_a
      return roots if roots.empty?
      need_portals = roots.select(&:portal_access_mode_specific?)
      ActiveRecord::Associations::Preloader.new(records: need_portals, associations: :portal_accesses).call if need_portals.any?
      roots
    end

    def portal_visibility_signature_for_itsm(folder)
      mode_token = folder.portal_access_mode
      mode_key = Solution::Folder.portal_access_modes[mode_token]
      ids = folder.portal_access_mode_specific? ? folder.portal_accesses.map(&:portal_id).uniq.sort : []
      [mode_key || mode_token, ids]
    end

    def compute_portal_login_config
      return [] unless account.multiple_portals_itsm_enabled?
      list = []
      account.portals.includes(:login_config).find_each do |portal|
        next if portal.main_portal? && portal.login_config&.login_type_all?
        next if valid_itsm_portal_login_config?(portal.login_config)
        list << { id: portal.id, name: portal.name }
      end
      list
    end

    def setup_msp_portal
      account.portals.includes(:login_config, :whitelisted_ip).find_each do |portal|
        # Remove ITSM portal whitelist ips except for main portal
        portal.whitelisted_ip&.destroy unless portal.main_portal?
        # Main portal: skip when no ITSM login config or access is "all" (no per-portal migration).
        next if portal.main_portal? && (portal.login_config.blank? || portal.login_config.login_type_all?)
        # Portal login_configs shape is validated in the controller (precheck) before this service runs.
        dept_id = get_department_from_login_configs(portal.login_config.login_configs)
        portal.update!(department_id: dept_id) if dept_id.present?
        # Remove login_config
        portal.login_config.destroy!
      end
    end

    def migrate_solution_folder_visibility_to_portal_category
      all_portal_ids = account.portals.ids.sort
      account.solution_categories.includes(:portals, :portal_solution_categories).find_each do |category|
        map_solution_category_to_portal!(category, all_portal_ids: all_portal_ids)
      end
      account.incr_portal_cache_version
    end

    def map_solution_category_to_portal!(category, all_portal_ids:)
      root_folder = category.folders.roots.includes(:portal_accesses).limit(1).take&.root_folder
      return if root_folder.nil?
      mapped = root_folder.portal_access_mode_all? ? all_portal_ids : root_folder.portal_accesses.map(&:portal_id)
      category.portal_ids = mapped
      category.save!(validate: false)
    end
  end
end
