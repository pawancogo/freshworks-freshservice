# frozen_string_literal: true

module Dashboard
  class BoardValidation < ApiValidation
    include Dashboard::Constants
    include AgentAvailabilityUtil
    include Gamification::GamificationUtil
    attr_accessor :name, :widgets, :id, :visibility, :loaded_at, :is_shared, :clone, :update

    REQUIRE_FEATURE_I18N_KEY = 'validation.dashboard.require_feature'

    validates :widgets, data_type: { rules: Array }
    validates :visibility, data_type: {rules: Integer }
    validates :name, data_type: {rules: String }
    validate :validate_visibility, if: -> { is_shared }
    validate :validate_visibility_agent_in_workspace, if: -> { is_shared }
    validate :validate_name, if: -> { is_shared }
    validate :feature_check, if: -> { widgets }
    validate :achievement_widget_validate, if: -> { is_shared } # this widget is available only for My Dashboard
    validate :validate_visibility_value, if: -> { clone }
    validate :validate_loaded_at_presence, if: -> { update }

    def validate_name
      @errors.add(:name, I18n.t('validation.dashboard.invalid_name')) if name.blank?
    end

    def validate_visibility
      @errors.add(:visibility, I18n.t('validation.dashboard.invalid_visibility')) unless WorkspaceStrategies::Helpers::Dashboard.fetch(:user_visibility).key?(visibility)
    end

    def validate_visibility_agent_in_workspace
      # As agent in workspace visibility allows only in multi workspace account
      @errors.add(:visibility, I18n.t('validation.dashboard.invalid_visibility')) if Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents].eql?(visibility) && !Workspace.multi_workspace_mode?
    end

    def validate_visibility_value
      @errors.add(:visibility, I18n.t('validation.dashboard.clone_visibility')) unless Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me].eql?(visibility)
    end

    def validate_loaded_at_presence
      @errors.add(:loaded_at, I18n.t('validation.dashboard.loaded_at')) if loaded_at.blank?
    end

    def achievement_widget_validate
      return unless widgets.is_a?(Array)
      widgets.each do |widget|
        if WIDGET_MODULE_TOKEN_BY_NAME['achievement'].eql?(widget[:type])
          @errors.add(:widgets, I18n.t('validation.dashboard.widget.unsupported_achievement'))
        end
      end
    end

    # adding feature check here instead of individual widget to support the existing front end code.
    def feature_check
      return unless widgets.is_a?(Array)
      widgets.each do |widget|
        next if widget['_destroy']
        case widget['type']
        when WIDGET_MODULE_TOKEN_BY_NAME['achievement'], WIDGET_MODULE_TOKEN_BY_NAME['leaderboard']
          gamification_feature
        when WIDGET_MODULE_TOKEN_BY_NAME['sla'], WIDGET_MODULE_TOKEN_BY_NAME['avg_resolution'], WIDGET_MODULE_TOKEN_BY_NAME['avg_first_response']
          freshvisuals_feature
        when WIDGET_MODULE_TOKEN_BY_NAME['agent_availability']
          agent_availability_check
        when WIDGET_MODULE_TOKEN_BY_NAME['onboarding']
          onboarding_feature_check
        when WIDGET_MODULE_TOKEN_BY_NAME['offboarding']
          offboarding_feature_check
        end
      end
    end

    def gamification_feature
      @errors.add(:gamification_feature_require, I18n.t(REQUIRE_FEATURE_I18N_KEY, feature: 'Gamification,Gamification Enable')) unless gamification_feature?
    end

    def freshvisuals_feature
      @errors.add(:freshvisuals_feature_require, I18n.t(REQUIRE_FEATURE_I18N_KEY, feature: 'Freshvisuals')) unless Account.current.features_included?(:freshvisuals)
    end

    def onboarding_feature_check
      @errors.add(:onboarding_feature_require, I18n.t(REQUIRE_FEATURE_I18N_KEY, feature: 'Onboarding')) unless
        Account.current.features_included?(:employee_onboarding)
    end

    def offboarding_feature_check
      @errors.add(:offboarding_feature_require, I18n.t(REQUIRE_FEATURE_I18N_KEY, feature: 'Offboarding')) unless
        Account.current.features_included?(:offboarding)
    end

    def agent_availability_check
      @errors.add(:round_robin_feature_require, I18n.t('validation.dashboard.require_feature', feature: 'Round Robin')) and return unless round_robin_feature?
      @errors.add(:round_robin_group_require, I18n.t('validation.dashboard.widget.round_robin_group_error')) and return unless round_robin_groups?
      @errors.add(:agent_availability_user_access, I18n.t('validation.dashboard.widget.unauthorized_access')) unless manage_agent_availability_privilege?
    end
  end
end
