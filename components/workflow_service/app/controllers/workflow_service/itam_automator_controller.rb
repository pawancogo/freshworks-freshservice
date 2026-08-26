# frozen_string_literal: true
# This class is responsible for Loading Asset Workflow UI.
module WorkflowService
  class ItamAutomatorController < BaseWorkflowController
    include Cmdb::AssetAutomationDefinition
    include Itil::PlaceHoldersHelper
    before_action { |c| c.requires_feature :hardware_asset_management }
    before_action :load_data, only: [:show, :edit]

    def show
      @show_page = true
      render partial: 'admin/workflows/client_based/index'
    end

    def edit
      @show_page = false
      render partial: 'admin/workflows/client_based/index'
    end

    private

    def load_data
      if ::Account.current.itam_powered_from_device42?
        @module_type = 'asset'
        @locations = locations
        @managed_by = ::Asset::Services::AssetFieldChoices.new('workspace_agents').call
        @managed_by_group = ::Asset::Services::AssetFieldChoices.new('wf_groups').call
        @placeholders = get_wf_asset_placeholders
      else
        flash[:error] = t('flash.workflow.edit_disabled')
        redirect_to Rails.application.routes.url_helpers.workspaces_admin_automators_path(workspace_id: params[:workspace_id], workflow_type: Workflow::Constants::EVENT_BASED_WF_TYPE) + '#asset_automators'
      end
    end

    def get_wf_asset_placeholders
      common_asset_wf_placeholders.tap do |placeholders|
        add_system_date_iso_placeholder(placeholders)
        add_account_url_placeholder(placeholders)
      end
    end
  end
end
