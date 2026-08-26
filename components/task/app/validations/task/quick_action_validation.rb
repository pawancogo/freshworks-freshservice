# frozen_string_literal: true
module Task
  class QuickActionValidation < ApiValidation
    attr_accessor :id, :assign, :value, :sub_value

    validates :id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }
    validates :assign, required: true, custom_inclusion: { in: ::Task::ApiTasksContants::ALLOWED_QUICK_ACTION_FIELDS }
    validates :value, :sub_value, custom_numericality: { only_integer: true, allow_nil: true, greater_than: 0 }
    validate :validate_active_status

    def initialize(request_params, item = nil)
      @item = item
      super
    end

    def validate_active_status
      status_id = assign.eql?('status') ? value : @item.status
      errors.add(:status_id, :invalid_status_id) unless Task::Status.fetch_active_status_ids(@item.taskable_type.demodulize.downcase).include?(status_id)
    end
  end
end
