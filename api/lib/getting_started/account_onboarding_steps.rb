# frozen_string_literal: true
module GettingStarted
  module AccountOnboardingSteps
    include OnboardingConstants

    private

    # Retrieves the list of basic onboarding steps for the current account type and creates a hash
    def self.onboarding
      WorkspaceStrategies::Helpers::AccountOnboarding.fetch('onboarding').index_with do |_step|
        build_criteria
      end.with_indifferent_access
    end

    # Retrieves the list of recommended features for the current account type
    # and dynamically calls the corresponding feature method for each category.
    def self.recommended_features
      WorkspaceStrategies::Helpers::AccountOnboarding.fetch('recommended_features').index_with do |feature|
        send("#{feature}_features")
      end.with_indifferent_access
    end

    # Retrieves additional recommendations for the current account type with their specific criteria
    # and builds a hash for each recommendation.
    def self.more_recommendations
      WorkspaceStrategies::Helpers::AccountOnboarding.fetch('more_recommendations').each_with_object({}) do |(recommendation, attributes), hash|
        hash[recommendation] = build_criteria(**attributes)
      end.with_indifferent_access
    end

    def self.ticketing_features
      {
        create_ticket: build_criteria,
        resolve_ticket: build_criteria,
        ai_incident_management: build_criteria(feature: Account.current.ticket_summary_enabled?),
        view_ticket_dashboard: build_criteria(feature: Account.current.esm_cloud_type?)
      }
    end

    def self.helpdesk_management_features
      {
        create_article: build_criteria,
        automate_ticket_resolution: build_criteria(feature: Account.current.workflow_feature_enabled?),
        create_custom_fields: build_criteria,
        create_ticket_report:build_criteria(feature: Account.current.esm_cloud_type?)
      }
    end

    def self.asset_management_features
      {
        create_asset: build_criteria(feature: feature_included?(:cmdb)),
        create_software_asset: build_criteria(feature: feature_included?(:cmdb)),
        automate_asset_discovery: build_criteria(feature: feature_included?(:cmdb))
      }
    end

    def self.it_management_features
      {
        connect_monitoring_tool: build_criteria(feature: feature_included?(:alert_management)),
        create_schedule: build_criteria(feature: feature_included?(:oncall_scheduling))
      }
    end

    def self.change_management_features
      {
        create_change: build_criteria(feature: feature_included?(:itil_modules)),
        setup_cab: build_criteria(feature: feature_included?(:itil_modules)),
        associate_change: build_criteria(feature: feature_included?(:itil_modules))
      }
    end

    def self.project_management_features
      {
        create_project: build_criteria(feature: feature_included?(:fr_project)),
        update_project: build_criteria(feature: feature_included?(:fr_project))
      }
    end

    def self.esm_features
      {
        create_workspace: build_criteria(feature: !msp?),
        setup_email_channel: build_criteria(feature: !msp?)
      }
    end

    def self.journey_features
      {
        create_journey: build_criteria(feature: feature_included?(:journeys)),
        initiate_journey:  build_criteria(feature: feature_included?(:journeys))
      }
    end

    def self.doc_management_features
      {
        create_doc_template: build_criteria(feature: feature_included?(:service_catalog))
      }
    end

    def self.feature_included?(feature_name)
      Account.current.features_included?(feature_name)
    end

    def self.build_criteria(industry: ALL_INDUSTRY, segment: ALL_SEGMENTS, feature: true)
      { industry: industry, segment: segment, feature: feature }
    end

    def self.msp?
      Account.current.msp_enabled?
    end
  end
end
