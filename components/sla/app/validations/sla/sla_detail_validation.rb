# frozen_string_literal: true
module Sla
  class SlaDetailValidation < ::ApiValidation

    attr_reader :id, :name, :priority, :resolution_time, :resolution_time_unit, :override_bhrs, :escalation_enabled

    validates :id, data_type: { rules: Integer }
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
    validates :priority, data_type: { rules: Integer }, custom_inclusion: { in: Itil::ChangeConstants::PRIORITY_NAMES_BY_KEY.keys }
    validates :resolution_time, data_type: { rules: Integer }
    validates :resolution_time_unit, data_type: { rules: Integer }, custom_inclusion: { in: Helpdesk::SlaDetail::TIME_UNITS.keys }
    validates :override_bhrs, data_type: { rules: 'Boolean' }
    validates :escalation_enabled, data_type: { rules: 'Boolean' }
  end
end
