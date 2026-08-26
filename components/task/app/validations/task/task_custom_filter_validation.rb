# frozen_string_literal: true
module Task
  class TaskCustomFilterValidation < FilterValidation
    attr_reader :query_hash, :name, :order_by, :order_type, :visibility, :group_id, :workspace_id

    validates :name, required: true, on: :create
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1 }
    validates :query_hash, required: true, data_type: {rules: Array}, array: { data_type: { rules: Hash } }, if: -> { query_hash.present? }
    validates :order_by, :order_type, required: true, data_type: { rules: String }, on: :create
    validates :order_type, custom_inclusion: { in: Task::ApiTasksContants::ORDER_TYPE }
    validates :order_by, custom_inclusion: { in: Task::ApiTasksContants::SUPPORTED_ORDER_BY_COLUMNS }
    validates :visibility, required: true, on: :create
    validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }
    validates :workspace_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, if: -> { Workspace.multi_workspace_mode? }
    validate :validate_workspace_id, if: -> { workspace_id && errors[:workspace_id].blank? }
    validates :group_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, if: :group_required?
    validate :validate_group_id, if: -> { group_id && errors[:group_id].blank? }
    validates :workspace_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, if: -> { Workspace.multi_workspace_mode? }
    validate :validate_taskable_type, :validate_query_hash, if: -> { query_hash.present? && errors[:query_hash].blank? }
    validate :validate_visibility, if: -> { visibility && errors[:visibility].blank? }
    private

    def group_required?
      visibility.eql?(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
    end

    def validate_group_id
      errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) if Account.current.groups_from_cache.detect { |x| x.id == group_id }.blank?
    end

    def validate_workspace_id
      errors.add(:workspace_id, message: :invalid_workspace) unless Account.current.workspaces_from_cache_by_display_ids.key?(workspace_id.to_i)
    end

    def validate_taskable_type
      errors.add(:query_hash, message: :" taskable not present") if query_hash.detect { |query| query['condition'].eql?('taskable_type') }.blank?
    end

    def validate_query_hash
      task_form_id = query_hash.detect { |x| x['condition'].eql?('taskable_type') }['value'].first.to_i
      # validation for unsupported taskable_type values
      allowed_parent_ids = Task::FilterConstants.parent_mapping_id_by_key.keys + [Task::FilterConstants::FILTER_ALL_PARENT_TYPES]
      errors.add(:query_hash, message: :invalid_value) and return unless allowed_parent_ids.include?(task_form_id)
      taskable_type = Task::FilterConstants.parent_mapping_id_by_key[task_form_id]
      query_hash.each_with_index do |query, index|
        query_validator = Task::TaskFilterQueryHashValidation.new(query, task_filtering_custom_fields(task_form_id), taskable_type)
        next if query_validator.valid?
        message = ErrorHelper.format_error(query_validator.errors, query_validator.error_options)
        messages = message.is_a?(Array) ? message : [message]
        errors.add(:"query_hash[#{index}]", message: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
      end
    end

    def task_filtering_custom_fields(parent_form_id)
      @custom_fld_names ||= begin
        if FormService::Constants::ID_TO_TASK_FORM_MAP.key?(parent_form_id)
          Account.current.send("#{FormService::Constants::FORM_MODULES.key(parent_form_id)}_form").safe_send(:supported_custom_fields_in_filtering).map(&:name)
        else
          []
        end
      end
    end

    def validate_visibility
      errors.add(:visibility, :invalid_visibility) if !Account.current.msp_ws_multi_select? && multi_workspace_agents?
    end

    def multi_workspace_agents?
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] == visibility
    end
  end
end
