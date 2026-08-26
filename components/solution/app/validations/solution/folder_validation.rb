# frozen_string_literal: true

module Solution
  class FolderValidation < ::ApiValidation
    CHECK_PARAMS_SET_FIELDS = %w(visibility).freeze
    attr_accessor :name, :description, :visibility, :category_id, :parent_id, :department_ids, :group_ids, :requester_group_ids, :manage_by_group_ids, :approval_settings, :translations, :workspace_ids, :applicable_to_workspace_ids, :folder_visibility, :portal_access_mode, :portal_ids

    validates :name, required: true, on: :create
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :parent_id, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true, on: [:create, :update]
    validates :description, data_type: { rules: String, allow_nil: true }
    validates :visibility, :category_id, required: true, on: :create, if: -> { !(Account.current.solution_folder_hierarchy_allowed?) || parent_id.nil? }
    validates :visibility, data_type: { rules: Integer }
    validate :validate_visibility, if: :visibility
    validates :category_id, custom_numericality: { only_integer: true, greater_than: 0 }

    validates_for_account :department_ids, required: true, if: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments] }, mode: :itsm
    validates_for_account :department_ids, absence: true, unless: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments] }, mode: :itsm

    validates :group_ids, required: true, if: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups] }
    validates :group_ids, absence: true, unless: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups] }

    validates :requester_group_ids, required: true, if: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups] }
    validates :requester_group_ids, absence: true, unless: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups] }

    validates :group_ids, :requester_group_ids, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0} }
    validates_for_account :department_ids, :workspace_ids, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0} }, mode: :itsm
    validates_for_account :applicable_to_workspace_ids, required: true, mode: :msp, on: :create
    validates_for_account :applicable_to_workspace_ids, data_type: { rules: Array, allow_nil: true }, custom_length: { minimum: 1, message: :blank }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, mode: :msp
    validates :approval_settings, data_type: { rules: Hash, allow_blank: true }
    validate :validate_approval_setting_keys, if: -> { errors[:approval_settings].blank? && approval_settings }
    validates_for_account :portal_access_mode, custom_inclusion: { in: Solution::Folder.portal_access_modes.keys}, allow_nil: true, mode: :itsm
    validates_for_account :portal_ids, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, mode: :itsm
    validates_for_account :portal_ids, required: true, if: :portal_access_mode_specific?, mode: :itsm
    validate_for_account :validate_specific_mode_multiple_portals, mode: :itsm
    validate_for_account :portal_specific_disallowed_when_msp_plugin_enabled, mode: :itsm

    validates_for_account :workspace_ids, required: true, if: -> { visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces] }, mode: :itsm
    validate_for_account :validate_applicable_to_workspace_ids, mode: :msp, if: -> { applicable_to_workspace_ids.present? && errors[:applicable_to_workspace_ids].blank? }
    validate_for_account :validate_visibility_workspace_mapping, mode: :msp, if: -> { parent_id.blank? && errors[:applicable_to_workspace_ids].blank? && errors[:visibility].blank? }

    validates :manage_by_group_ids, data_type: { rules: Array, allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
    validates_with Solution::SupportedLanguageValidator, if: -> { Account.current.kbase_multilingual_enabled? }

    def initialize(request_params, folder = nil, allow_string_param = false)
      self.skip_hash_params_for_parameters = ['translations']
      super(request_params, folder, allow_string_param)
    end

    def portal_access_mode_specific?
      modes = Solution::Folder.portal_access_modes
      modes[portal_access_mode] == modes[:specific]
    end

    private

    def attributes_to_be_stripped
      ['name']
    end

    def validate_approval_setting_keys
      return if approval_settings.blank?
      if approval_settings[:approval_type].nil?
        errors.add(:approval_type_approval_settings, I18n.t('solutions.errors.approval_type_missing'))
      else
        allowed_approval_types = [Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone],
                                  Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:first_responder]]
        errors.add(:approval_settings, I18n.t('solutions.errors.invalid_approval_type', approval_type: approval_settings[:approval_type])) unless allowed_approval_types.include?(approval_settings[:approval_type])
      end
      return if approval_settings[:approver_ids].present?
      errors.add(:approver_ids_approval_settings, I18n.t('solutions.errors.approval_ids_missing'))
    end

    def validate_applicable_to_workspace_ids
      errors.add(:applicable_to_workspace_ids, I18n.t('solutions.errors.invalid_workspace_ids')) if applicable_to_workspace_ids.size > 1 && applicable_to_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def validate_visibility_workspace_mapping
      fld_visibility = visibility.presence || folder_visibility
      errors.add(:visibility, I18n.t('solutions.errors.invalid_visibility')) if (fld_visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]) && !applicable_to_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def validate_visibility
      errors.add(:visibility, message: :not_included, list: WorkspaceStrategies::Helpers::Solution.fetch(:folder_visibility).join(',')) unless WorkspaceStrategies::Helpers::Solution.fetch(:folder_visibility).include?(visibility)
    end

    def validate_specific_mode_multiple_portals
      return unless Account.current.multiple_portals_itsm_enabled?
      return unless portal_access_mode_specific?
      return if Account.current.total_portals > 1
      errors.add(:portal_access_mode, :not_allowed_for_single_portal)
    end

    def portal_specific_disallowed_when_msp_plugin_enabled
      return unless Account.current.msp_enabled?
      return unless portal_access_mode_specific?
      errors.add(:portal_access_mode, :not_allowed_with_msp_plugin)
    end
  end
end
