# frozen_string_literal: true

module Solution
  class SolutionFolderApproverValidator
    def initialize(params:, folder: nil)
      @params = params
      @folder = folder
    end
    VISIBILITIES_REQUIRED_VALIDATION = [Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces], Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups]]
    def valid?
      return true if skip_validation?
      Account.current.users.where(id: approval_settings.dig(:approver_ids)).all? do |approver|
        approver.agent.all_solutions_permission || visible_to_approver?(approver) || manage_by_approver?(approver)
      end
    end
    def managed_by_all_groups?
      # when manage_by_group is set to all groups, UI is sending empty array in manage_by_group_ids.
      # this attribute is used to set destroy true in managing_group_folder_attributes, hence checking it here.
      # when creating a new folder managing_group_folder_attributes are not populated so manage_by_group_ids.empty? is checked.
      @params.dig(:managing_group_folder_attributes, :_destroy).present? || manage_by_group_ids.empty?
    end

    def skip_validation?
      approval_settings.blank? || VISIBILITIES_REQUIRED_VALIDATION.exclude?(visibility)
    end
    def approval_settings
      @params[:approval_settings] || @folder&.approval_settings
    end

    def visible_to_approver?(approver)
      approver_belongs_to_groups?(approver) || approver_belongs_to_workspace?(approver)
    end
    def approver_belongs_to_workspace?(approver)
      visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces]) && (workspace_ids & approver.workspace_ids).present?
    end
    def approver_belongs_to_groups?(approver)
      visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups]) && (group_ids & approver.group_ids).present?
    end
    def manage_by_approver?(approver)
      managed_by_all_groups? || (manage_by_group_ids & approver.group_ids).present?
    end

    def group_ids
      @params[:group_ids].presence || existing_group_ids
    end

    def workspace_ids
      @params[:workspace_ids].presence || existing_workspace_ids
    end

    def manage_by_group_ids
      @params[:manage_by_group_ids].presence || existing_manage_by_group_ids
    end

    def existing_group_ids
      (@folder&.groups || []).map(&:id)
    end

    def existing_manage_by_group_ids
      @folder&.manage_by_group_ids || []
    end

    def existing_workspace_ids
      (@folder&.workspaces || []).map(&:display_id)
    end

    def visibility
      @params[:visibility] || @folder.visibility
    end
  end
end
