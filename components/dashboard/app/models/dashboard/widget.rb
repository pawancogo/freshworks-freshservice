# frozen_string_literal: true

# widget will be made inactive in following scenarios
#- feature drop, filter visibility change, filter group access and if removed from group or group is deleted
#- Barchart if categoried field is destroyed
# widget will be active but still not rendered in UI when the agent's role is changed and privilege is revoked
module Dashboard
  class Widget < ApplicationRecord
    include Dashboard::Constants
    include Dashboard::Widgets::GridConfig
    include Dashboard::Widgets::ConfigData
    include AgentAvailabilityUtil
    include Gamification::GamificationUtil

    self.table_name = 'dashboard_widgets'

    xss_sanitize only: [:name], html_amp_sanitize: [:name]

    belongs_to_account
    belongs_to :dashboard, class_name: 'Dashboard::Board'

    before_validation :default_module_type

    validates_presence_of :grid_config, :widget_type

    validates_inclusion_of :widget_type, in: WIDGET_MODULES_BY_TOKEN.keys

    validates_inclusion_of :module_type, in: MODULE_TYPE_VS_NAME.keys

    scope :all_active, -> { where(active: true) }
    scope :ticket_scorecards, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], module_type: MODULE_NAME_VS_TYPE[:ticket], active: true) }
    scope :default_scorecards, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], module_type: [MODULE_NAME_VS_TYPE[:ticket], MODULE_NAME_VS_TYPE[:onboarding], MODULE_NAME_VS_TYPE[:offboarding], MODULE_NAME_VS_TYPE[:journey]], active: true) }
    scope :es_widgets, -> { where(widget_type: ES_WIDGETS.values) }
    scope :freshvisuals, -> { where(widget_type: FRESHVISUAL_WIDGETS.values) }

    scope :scorecards, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], active: true) }
    scope :barcharts, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME['barchart'], active: true) }

    # scope scorecards, barcharts, leaderboards, achievements, agent_availabilitys and approvals
    %w(leaderboard achievement agent_availability approval).each do |widget|
      scope "#{widget}s".to_sym, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME[widget]) }
    end

    scope :ticket_scorecards, -> { where(widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], module_type: MODULE_NAME_VS_TYPE[:ticket], active: true) }

    def default_module_type
      self.module_type = module_type.presence || MODULE_NAME_VS_TYPE[:other]
    end

    def module_name
      MODULE_TYPE_VS_NAME[module_type]
    end

    def module_name_in_str
      MODULE_TYPE_VS_STR_NAME[module_type]
    end

    def gamification_module?
      GAMIFICATION_WIDGETS.include?(WIDGET_MODULES_BY_NAME[widget_type])
    end
  end
end
