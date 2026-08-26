# frozen_string_literal: true

RiskProfiles::Engine.routes.draw do
  # ──────────────────────────────────────────────────────────────
  # Unified risk profile routes
  #
  # Every risk profile type (risk-profiles, sla-profiles, etc.) is served
  # by the single PoliciesController. The :policy_type param is
  # resolved to a contract via PolicyContractResolver.
  #
  # To add a new risk profile type:
  #   1. Create a contract   (e.g. RiskProfiles::RiskProfileContract)
  #   2. Register it          in RiskProfiles::RiskProfileResolver::REGISTRY
  #   3. Add the slug below   (e.g. 'risk-profile')
  # ──────────────────────────────────────────────────────────────

  risk_profile_routes = proc do
    %w[risk-profiles].each do |slug|
      resources slug.tr('-', '_').to_sym,
                path: slug,
                only: [:index, :show, :create, :update, :destroy],
                controller: 'risk_profiles/risk_profiles',
                defaults: { risk_profile_type: slug } do
        member do
          put 'save-draft', action: :save_draft
          put 'activate-profile', action: :activate_profile
          get 'fetch-associated-policies', action: :fetch_associated_policies
        end
      end
    end
  end

  private_routes_for(risk_profile_routes, { scope: '/ws/:workspace_id' })
end
