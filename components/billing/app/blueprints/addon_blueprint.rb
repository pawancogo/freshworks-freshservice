# frozen_string_literal: true
class AddonBlueprint < ApplicationBlueprint
  view :fs_orch_pack_skeleton do

    field :data do |data, _|
      {
        total_units: data[:total_trans],
        used_units: data[:used_trans],
        comsumption_per: data[:comsumption_per],
        left_units: data[:left_trans]
      }
    end

  end

  view :itim_pack_skeleton do

    field :data do |data, _|
      {
        total_units: data[:total_itim_count_including_free_and_paid],
        used_units: data[:total_itim_consumed],
        left_units: data[:total_itim_count_including_free_and_paid] - data[:total_itim_consumed]
      }
    end

  end

  view :connector_app_skeleton do
    field :attributes do |data, _|
      {
          auto_recharge_threshold_percentage: data[:threshold_percentage],
          auto_recharge_options: data[:packs],
          autorecharge_enabled: data[:addon_config]&.auto_recharge_enabled || false,
          auto_recharge_value: data[:addon_config]&.recharge_quantity || 0
      }
    end
  end
end
