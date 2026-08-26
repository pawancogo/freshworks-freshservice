# frozen_string_literal: true
module Itil
  class ApiPlanningFieldsDelegator < BaseDelegator
    attr_accessor :item

    validate :planning_field_absence, on: :create
    validate :planning_field_presence, on: [:update, :destroy]
    validate :validate_freeze_config, if: -> { errors.blank? && change? }

    def initialize(record, options)
      @parent = record
      @planning_type = set_planning_type(options[:type])
      @item = @parent.safe_send(@planning_type)
      super(record)
    end

    private

    # Handled for change module -> for setting custom planning field type
    def set_planning_type(type)
      type.concat("_#{Account.current.id}") if custom_planning_type?(type)
      type
    end

    def custom_planning_type?(type = nil)
      return @custom_planning_type if defined?(@custom_planning_type)
      @custom_planning_type = @parent.class.name.eql?('Itil::Change') && Itil::ApiChildObjectConstants::Planning::TYPES_MAPPING[:itil_change].exclude?(type.to_sym)
    end

    def planning_field_absence
      errors.add(:id, :duplicate_value) and return if @item.present?
      if custom_planning_type?
        planning_field = @parent.workspace.change_planning_fields_from_cache.detect { |f| f.name.eql?(@planning_type) }
        @item = @parent.build_planning_details(planning_field.id) and return
      end
      @item = @parent.safe_send("build_#{@planning_type}")
    end

    def planning_field_presence
      errors.add(:id, :item_not_found) if @item.blank?
    end

    def change?
      @parent.class.name.eql?('Itil::Change')
    end

    def validate_freeze_config
      planning_field_id = @item.class.name.eql?('Itil::ChangeAnalysisPlan') ? @item.field_id : Itil::ChangeConstants::ASSOCIATION_FREEZE_CONFIG[@item.name]
      frozen_fields = @parent.get_frozen_fields
      errors.add(:planning_field, message: :change_lifecycle_error, code: :violated_change_lifecycle) if frozen_fields.include?(planning_field_id)
    end
  end
end
