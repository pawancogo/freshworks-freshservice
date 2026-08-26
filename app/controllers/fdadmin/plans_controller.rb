# frozen_string_literal: true

class Fdadmin::PlansController < Fdadmin::DevopsMainController
  before_action :verify_mkp_signature, :marketplace_v2, only: [:plans]
  skip_before_action :verify_signature, only: [:plans]
  def plans
    render json: {error: 'Not Found'}, status: :not_found and return unless @marketplace_v2
    plans = []
    SubscriptionPlan.order('amount ASC').each do |plan|
      plans.append({name: plan.display_name, variant: plan.name})
    end
    render json: {plans: plans}
  end
end
