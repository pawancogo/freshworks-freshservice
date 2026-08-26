# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class IndexService
      attr_reader :workspace, :params

      def initialize(workspace:, params:)
        @workspace = workspace
        @params = params
      end

      def call
        risk_profiles = filter_risk_profiles(scoper).includes(:draft_risk_profile).to_a
        load_associated_risk_policies_count(risk_profiles)
        risk_profiles
      end

      private

      def scoper
        workspace.change_risk_profiles
      end

      def load_associated_risk_policies_count(risk_profiles)
        profile_ids = risk_profiles.map(&:id)
        policies_by_profile = ::Policy::Policies::FetchAssociatedPoliciesService.new(
          policy_attribute: 'action_data',
          risk_profile_ids: profile_ids,
          status: :published,
          only_count_flag: true
        ).call
        risk_profiles.each { |risk_profile| risk_profile.associated_policy_count = (policies_by_profile[risk_profile.id] || {})[:count].to_i }
      end

      def filter_risk_profiles(scope)
        scoped = apply_active_filter(scope)
        scoped = filter_risk_profiles_by_search_term(scoped)
        sort_risk_profiles(scoped)
      end

      def apply_active_filter(scope)
        return scope unless params[:active].to_s == 'true'
        scope.where(status: :active)
      end

      def sort_risk_profiles(scope)
        column, direction = get_sortable_field_and_order
        scope.order(column => direction)
      end

      def get_sortable_field_and_order
        column = params[:sort_by].present? ? params[:sort_by].to_s.underscore.to_sym : :created_at
        order = params[:order].to_s.casecmp('desc').zero? ? :desc : :asc
        [column, order]
      end

      def filter_risk_profiles_by_search_term(scope)
        search_term = ::RiskProfiles::RiskProfile.sanitize_sql_like(params[:search_term].to_s.strip.downcase) if params[:search_term].present?
        return scope.where(published_risk_profile_id: nil) if search_term.blank? || search_term.nil?

        base_scope = scope.where(published_risk_profile_id: nil)

        drafts_with_matching_search_term = scope.where.not(published_risk_profile_id: nil).draft.where('LOWER(risk_profiles.name) LIKE ?', "%#{search_term}%")
        parent_ids_of_drafts_with_matching_search_term = drafts_with_matching_search_term.unscope(:order).select(:published_risk_profile_id)

        risk_profiles_with_search_term_in_name = base_scope.where('LOWER(risk_profiles.name) LIKE ?', "%#{search_term}%")
        published_profiles_with_search_term_in_draft = base_scope.where(id: parent_ids_of_drafts_with_matching_search_term)
        risk_profiles_with_search_term_in_name.or(published_profiles_with_search_term_in_draft)
      end
    end
  end
end
