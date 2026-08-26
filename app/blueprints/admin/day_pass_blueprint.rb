# frozen_string_literal: true
module Admin
  class DayPassBlueprint < ApplicationBlueprint
    view :actor do
      fields :id, :name, :email
    end

    view :day_pass_config do
      fields :id, :account_id, :available_passes, :auto_recharge, :recharge_quantity, :created_at, :updated_at
    end

    view :basic do
      exclude :id
      field :success
      field :day_pass_config, view: :day_pass_config, if: ->(obj, _options) { obj[:day_pass_config].present? }
      field :day_pass_amounts, default: [], if: ->(obj, _options) { obj[:day_pass_amounts].present? }
    end

    view :activities do
      fields :action, :created_at, :timestamp, :content, :before_time, :start_token
      field :actor, view: :actor
    end
  end
end
