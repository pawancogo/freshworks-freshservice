# frozen_string_literal: true
module Sla
  module PolicyConstants

    PARENT_ENTITY = {
      ticket: 0,
      problem: 1,
      change: 2,
    }.freeze

    MAX_SLAS_PER_MODULE = 500

    MAX_CONDITIONS_PER_SLA = 50

    SLA_DETAIL_ACCESSIBLE_FIELDS = [
      :id,
      :name,
      :priority,
      :resolution_time,
      :resolution_time_unit,
      :override_bhrs,
      :escalation_enabled
    ].freeze

    SLA_ACCESSIBLE_FIELDS = [
      :name,
      :description,
      :active,
      :parent_entity, # cannot be overwritten by user.
      conditions: [:all, :any],
      escalations: [
        resolution: Array.new(3) { |i| [(i + 1).to_s, [:ag_list, :agents_id, :time]] }
      ],
      sla_details_attributes: SLA_DETAIL_ACCESSIBLE_FIELDS
    ].deep_freeze

    SLA_DETAILS_PERMIT_KEYS = [:name, :priority, :id, :response_time, :resolution_time, :override_bhrs, :escalation_enabled, :response_time_unit, :resolution_time_unit]

    SLA_DETAILS_KEYS = {
      '0' => SLA_DETAILS_PERMIT_KEYS,
      '1' => SLA_DETAILS_PERMIT_KEYS,
      '2' => SLA_DETAILS_PERMIT_KEYS,
      '3' => SLA_DETAILS_PERMIT_KEYS
    }
  end
end

