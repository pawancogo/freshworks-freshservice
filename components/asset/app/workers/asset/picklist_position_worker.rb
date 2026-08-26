# frozen_string_literal: true
module Asset
  class PicklistPositionWorker < BaseWorker
    sidekiq_options queue: :cmdb_dynamic_picklist_choice, retry: 3

    def perform(args)
      picklist_position_key = nil
      begin
        Rails.logger.info("Evaluating & assigning position to choices for account #{Account.current.id} and field #{args[:dd_field_name]}")
        dd_field = Account.current.ci_type_fields.find_by(name: args[:dd_field_name])
        picklist_position_key = Itil::RedisKeys::CMDB_PICKLIST_POSITION_LOCK % { account_id: Account.current.id, dd_field_id: dd_field.id }
        assign_position(dd_field)
      rescue => e
        Rails.logger.error("class=cmdb_picklist_dynamic_choice_processor, method=perform, account_id=#{Account.current.id}, field=#{args[:dd_field_name]} exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(20)}")
      ensure
        remove_key(picklist_position_key)
      end
    end

    private

    def assign_position(dd_field)
      picklist_values = dd_field.picklist_values
      current_max_position = picklist_values.reject { |record| record.position.nil? }.max_by(&:position)&.position || 0
      # Do position assignment for pending choices
      picklist_values.where('position IS NULL').order(:created_at).each do |record|
        current_max_position += 1
        record.update!(position: current_max_position)
      end
    end

    def remove_key(picklist_position_key)
      BaseRedis.remove_key(picklist_position_key) if BaseRedis.key_exists?(picklist_position_key)
    end
  end
end
