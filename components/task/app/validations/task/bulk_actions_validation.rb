# frozen_string_literal: true
module Task
  class BulkActionsValidation < ApiValidation
    attr_reader :ids, :status, :group_id, :owner_id, :notify_before, :custom_fields, :parent_types

    validates :ids, required: true, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } },
                                  custom_length: { maximum: Task::ApiTasksContants::BULK_ACTION_LIMIT, message: :array_too_long, element_type: 'IDs' }
    validates :owner_id, :group_id, custom_numericality: { only_integer: true, greater_than: 0 }
    validates :parent_types, data_type: { rules: Array }, custom_length: { is: Task::ApiTasksContants::VALID_PARENT_TYPES_CNT_FOR_UPDATE, message: 'Please select a single parent module' }, on: [:update_multiple], if: -> { status.present? }
    validates :status, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: proc { |obj| Task::Status.fetch_active_status_ids(obj.parent_types.first.demodulize.downcase) }}
    validates :notify_before, custom_numericality: { only_integer: true, greater_than: -1 }, custom_inclusion: { in: Itil::ItTask::NOTIFY_TIME_KEY_BY_TOKEN.values }, on: [:update_multiple]
    validates :custom_fields, data_type: { rules: Hash }, on: [:update_multiple]

    def initialize(request_params)
      super(request_params)
    end
  end
end
