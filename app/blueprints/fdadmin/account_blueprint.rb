# frozen_string_literal: true

class Fdadmin::AccountBlueprint < ApplicationBlueprint
  view :account_info do
    fields :name, :full_domain
    field :id, name: :account_id
    field :plan do |obj|
      {name: obj.subscription_from_cache.subscription_plan&.display_name,
       active_explore_plan_name: obj.fetch_active_explore_plan_name,
       variant: obj.subscription_from_cache&.subscription_plan&.name, }
    end
    field :payment do |obj|
      {renewal_period: obj.subscription_from_cache&.renewal_period,
       size: obj.subscription_from_cache&.agent_limit,
       currency_code: obj.subscription_from_cache&.currency.name,
       mode: obj.subscription_from_cache&.card_number.present? ? 'card' : 'offline', }
    end
    field :state, name: :status do |obj|
      obj.subscription_from_cache&.state
    end
    field :marketplace_sku, name: :sku
  end
end
