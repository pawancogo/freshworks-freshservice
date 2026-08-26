# frozen_string_literal: true
class Sandbox::Callback::BusinessCalendarHandler

  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @bc_data = get_callback_hash(data, "BusinessCalendar")
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  private

  def current_account
    Account.current
  end

  def assign_attribute(business_calendar, column, value)
    value = JSON.generate(value) if column == :condition_data && value
    business_calendar.send(:write_attribute, column, value)
  end

  def assign_primary_key(object)
    object.safe_send(:write_attribute, :id, @import_mapper_info.dig(BUSINESSCALENDAR_MODEL.to_sym, @id))
  end

  def get_business_calendar
    if @operation.eql?(OPERATION_MODIFIED)
      business_calendar = @bc_data.key?(:deleted) ? current_account.all_business_calendars.where(id: @id).first : current_account.business_calendar.where(id: @id).first
      business_calendar ||= current_account.all_business_calendars.where(id: @id).first
      @bc_data.each do |column, value|
        assign_attribute(business_calendar, column, value[1])
      end
    else
      business_calendar = current_account.business_calendar.new
      @bc_data.each do |column, value|
        assign_attribute(business_calendar, column, value)
      end
    end
    business_calendar.instance_variable_set(:@previously_changed, business_calendar.changes)
    business_calendar
  end

  def execute_pre_added
    @added_bc = get_business_calendar
  end

  def execute_post_added
    return unless @added_bc
    assign_primary_key(@added_bc) # business hour policy migration cleanup code.
    @added_bc.trigger_sb_post_add
  end

  def execute_pre_modified
    @modified_bc = get_business_calendar
  end

  def execute_post_modified
    @modified_bc.trigger_sb_post_modify if @modified_bc
  end

  def execute_pre_deleted
    @deleted_bc = get_business_calendar
    @deleted_bc.instance_variable_set(:@destroyed, true)
  end

  def execute_post_deleted
    @deleted_bc.trigger_sb_post_delete if @deleted_bc
  end

end