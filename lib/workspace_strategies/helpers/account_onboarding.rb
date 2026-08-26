# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module AccountOnboarding
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      include ::DewHelper

      SURVEY_EVENT_NAME = INTERSTELLAR_CONFIG['survey_event_name']
      COMMON_RECOMMENDED_FEATURES =  %w[ticketing helpdesk_management].freeze
      ESM_SKU_RECOMMENDED_FEATURES = (COMMON_RECOMMENDED_FEATURES + %w[journey doc_management esm]).freeze
      ITSM_RECOMMENDED_FEATURES = (COMMON_RECOMMENDED_FEATURES + %w[asset_management it_management change_management project_management esm]).freeze

      private

      def allowed_keys
        @allowed_keys ||= %i[onboarding_questionnaire i18n_key_context onboarding_partial_path onboarding_questionnaire_event_payload onboarding recommended_features more_recommendations step_completion_mapping].freeze
      end

      def questionnaire_v1
        {
          q1: { type: 'multi-dropdown', num_of_options: 7, has_sub_text: false, id: 'primary-focus-select', has_option_sub_text: false },
          q2: { type: 'radio', num_of_options: 6, has_sub_text: false, id: 'team-size-radio', has_option_sub_text: false },
          q3: { type: 'dropdown', num_of_options: 11, has_sub_text: false, id: 'industry-select', has_option_sub_text: false },
        }
      end

      def questionnaire_v2
        {
          q4: { type: 'dropdown', num_of_options: 5, has_sub_text: false, id: 'role-select', has_option_sub_text: true }
        }
      end

      def itsm_onboarding_questionnaire
        return esm_onboarding_questionnaire if Account.current.esm_cloud_type?
        questionnaire_v1.merge(Account.current.grow_onboarding_questions? ? questionnaire_v2 : {})
      end

      def msp_onboarding_questionnaire
        {
          q1: { type: 'multi-dropdown', num_of_options: 7, has_sub_text: false, id: 'primary-focus-select', has_option_sub_text: true },
          q2: { type: 'radio', num_of_options: 6, has_sub_text: false, id: 'team-size-radio', has_option_sub_text: false },
          q3: { type: 'multi-dropdown', num_of_options: 9, has_sub_text: false, has_option_sub_text: true },
        }
      end

      def esm_onboarding_questionnaire
        {
          q1: { type: 'radio', num_of_options: 5, has_sub_text: true, id: 'department-radio', has_option_sub_text: false },
        }
      end

      def msp_i18n_key_context
        'msp_'
      end

      def itsm_i18n_key_context
        ''
      end

      def itsm_onboarding_partial_path(primary_workspace:)
        # todo: 'itil/getting_started' partial is not available need to reconfirm.
        return esm_onboarding_partial_path(primary_workspace) if Account.current.esm_cloud_type?
        primary_workspace ? 'itil/getting_started/enhanced_v5' : 'itil/getting_started'
      end

      def msp_onboarding_partial_path(primary_workspace:)
        'itil/getting_started/enhanced_v5'
      end

      def esm_onboarding_partial_path(primary_workspace)
        (Account.current.workspaces_from_cache.length == 1 || primary_workspace) ? 'itil/getting_started/enhanced_v5' : 'itil/getting_started'
      end

      def itsm_onboarding_questionnaire_event_payload(answers:)
        nil
      end

      def msp_onboarding_questionnaire_event_payload(answers:)
        questions = I18n.t('user_onboarding.msp_getting_started_enhanced.questionnaire')
        payload = {
          event: {
            event_name: SURVEY_EVENT_NAME,
            goals_with_Freshservice_for_MSPs: Array(answers['q1']).map { |opt| questions[:q1][:options][opt.to_sym][:des].gsub(/%{{(.*?)}}/, '\1') },
            team_size: questions[:q2][:options][answers['q2'].first.to_sym].gsub('-', ' to '),
            services_offered_by_msp: Array(answers['q3']).map { |opt| questions[:q3][:options][opt.to_sym][:des].gsub(/%{{(.*?)}}/, '\1') },
          }
        }
        payload
      end

      def common_onboarding_steps
        @common_onboarding_steps ||= %w[invite_agents setup_email setup_portal].freeze
      end

      def itsm_onboarding
        @itsm_onboarding ||= (common_onboarding_steps + %w[customize_agent_portal]).freeze
      end

      def msp_onboarding
        @msp_onboarding ||= (common_onboarding_steps + %w[create_workspace]).freeze
      end

      def itsm_recommended_features
        return ESM_SKU_RECOMMENDED_FEATURES if Account.current.esm_cloud_type?
        ITSM_RECOMMENDED_FEATURES
      end

      def msp_recommended_features
        COMMON_RECOMMENDED_FEATURES
      end

      def itsm_more_recommendations
        {
          popular_integrations: {},
          sso: { segment: %w[mm enterprise] },
          data_security: { segment: %w[mm enterprise] },
          hippa: { industry: %w[healthcare] },
          sandbox: { segment: %w[mm enterprise], feature: Account.current.features_included?(:sandbox_display)  },
          msp: { industry: %w[managed_services_provider] }
        }
      end

      def msp_more_recommendations
        @msp_more_recommendations ||= {}
      end

      def itsm_step_completion_mapping
        return GettingStarted::StepCompletionMappingConstants::ESM_STEP_COMPLETION_MAPPING if Account.current.esm_cloud_type?
        GettingStarted::StepCompletionMappingConstants::ITSM_STEP_COMPLETION_MAPPING
      end

      def msp_step_completion_mapping
        GettingStarted::StepCompletionMappingConstants::MSP_STEP_COMPLETION_MAPPING
      end
    end
  end
end
