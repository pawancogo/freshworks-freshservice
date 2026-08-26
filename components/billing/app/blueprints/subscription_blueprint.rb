# frozen_string_literal: true
class SubscriptionBlueprint < ApplicationBlueprint
  extend Billing::BlueprintHelpers::Subscription

  view :valid_subscription_change do

    field :result do |validator, _options|
      !validator.errors.any?
    end

    include_view :subscription_changes
  end

  view :compute_plan_details do
    field :subscription do |data, _options|
      {
        plan_quantity: plan_quantity(data),
        addons: addons(data),
      }
    end
    field :confirmation_content do |data, _|
      {
        content: confirmation_content(data)
      }
    end
  end

  view :valid_non_recurring_addon do

    field :result do |validator, _options|
      validator.errors.any? ? Ubx::Constants::UNAUTHORIZED : Ubx::Constants::AUTHORIZED
    end

    include_view :subscription_changes
  end

  view :subscription_changes do

    field :error, if: -> (_field_name, validator, _options) { validator.errors.any? } do |validator, _options|
      {}.tap do |hsh|
        hsh[:addon_id] = validator.addon_id if validator.respond_to?(:addon_id)
        hsh[:message] = validator.errors[:base].first
      end
    end

    field :skip_offline_validation, if: -> (_field_name, validator, _options) { validator.skip_offline_validation } # ubx expects this param only if offline validation is skipped.
  end

  view :associated_skeleton do

    fields :agent_limit, :state, :renewal_period, :plan_id, :day_pass_amount, :free_agents, :asset_size, :payment_status, :cmrr, :next_renewal_at, :billing_period, :currency_name, :deal_amount

    association :subscription_addon_mappings, blueprint: SubscriptionAddonMappingsBlueprint, view: :associated_skeleton
    # subscription plan model data.
    field :plan_name do |obj|
      obj.subscription_plan&.name
    end

    field :display_name do |obj|
      obj.subscription_plan&.display_name
    end

    field :setup_amount do |obj|
      obj.subscription_plan&.setup_amount
    end

    field :exchange_rate do |obj|
      obj.currency_exchange_rate.to_s
    end

    field(:fr_account_id) { Account.current.fr_app.nil? ? nil : Account.current.fr_app.configs[:inputs][:fr_account_id] }
    field(:bundle_id) { Account.current.freshid_bundle_id }
  end
end
