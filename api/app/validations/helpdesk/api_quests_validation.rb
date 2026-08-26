# frozen_string_literal: true
module Helpdesk
  class ApiQuestsValidation < FilterValidation
    include Helpdesk::ApiQuestsConstants

    attr_reader :filter, :workspace_id

    validate :filter_present, if: -> { filter }
    validates :workspace_id, required: true, custom_inclusion: { in: proc { Account.current.workspaces_from_cache_by_display_ids.keys - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, ignore_string: :allow_string_param, detect_type: true }

    def filter_present
      @errors.add(:filter, I18n.t('validation.invalid_filter')) unless FILTER.include?(filter)
    end
  end
end
