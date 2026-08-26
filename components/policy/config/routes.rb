# frozen_string_literal: true

Policy::Engine.routes.draw do
  # ──────────────────────────────────────────────────────────────
  # Unified policy routes
  #
  # Every policy type (risk-policies, sla-policies, etc.) is served
  # by the single PoliciesController. The :policy_type param is
  # resolved to a contract via PolicyContractResolver.
  #
  # To add a new policy type:
  #   1. Create a contract   (e.g. Policy::Change::SlaPolicyContract)
  #   2. Register it          in Policy::Contracts::ContractResolver::REGISTRY
  #   3. Add the slug below   (e.g. 'sla-policies')
  # ──────────────────────────────────────────────────────────────

  policy_routes = proc do
    %w[risk-policies xla-policies].each do |slug|
      resources slug.tr('-', '_').to_sym, path: slug, only: [:index, :show, :create, :update, :destroy],
               controller: 'policies', defaults: { policy_type: slug } do
        member do
          post :toggle
          put :publish
          put :save_draft
        end
        collection do
          post :reorder
        end
      end
    end
  end

  private_routes_for(policy_routes, { scope: '/ws/:workspace_id' })
end
