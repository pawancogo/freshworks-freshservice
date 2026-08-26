# frozen_string_literal: true
module Problem
  class SolutionValidation < ::ApiValidation
    attr_reader :type, :article_type, :search_key, :language, :workspace_id
    attr_accessor :workspace_ids, :language_ids

    validates :type, custom_inclusion: { in: Problem::SolutionConstants::TYPES },
      allow_nil: false, on: :update

    validates :article_type, custom_inclusion: { in: Solution::Constants::TYPE_NAMES_BY_KEY.keys, ignore_string: :allow_string_param },
      allow_nil: false, on: :search_solution

    validates :search_key, data_type: { rules: String, allow_nil: true },
      custom_length: { minimum: Problem::SolutionConstants::SEARCH_TERM_MIN_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short },
      if: -> { errors[:article_type].blank? }, on: :search_solution

    validates :workspace_id, required: true, custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param },
      if: -> { Workspace.multi_workspace_mode? && errors[:article_type].blank? && errors[:search_key].blank? }, on: :search_solution

    validates :language, custom_inclusion: { in: proc { |x| x.language_ids } },
      if: -> { errors[:article_type].blank? && errors[:search_key].blank? && errors[:workspace_id].blank? }, on: :search_solution

    def initialize(request_params, item, allow_string_param)
      super
      @workspace_ids = User.current.user_workspaces(:view_problems).map(&:display_id) |
        [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] if Workspace.multi_workspace_mode?
      @language_ids = Account.current.supported_languages if Account.current.kbase_multilingual_enabled?
    end
  end
end
