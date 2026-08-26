# frozen_string_literal: true

module Entity
  class EntityDelegator < BaseDelegator
    validate :validate_workspace_ids, if: -> { @workspace_ids.present? }

    def initialize(params, action = nil, item = nil)
      @item = item
      @action = action
      @workspace_ids = params[:workspace_ids]
      super(@item)
    end

    private

    def validate_workspace_ids
      valid_ids = Account.current.workspaces.visible.where(display_id: @workspace_ids).pluck(:display_id)
      invalid_ids = @workspace_ids - valid_ids
      errors.add(:workspace_ids, message: :invalid_list, list: invalid_ids.join(', ')) if invalid_ids.any?
    end
  end
end
