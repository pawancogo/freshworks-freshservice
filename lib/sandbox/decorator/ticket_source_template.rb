class Sandbox::Decorator::TicketSourceTemplate
  
  include Sandbox::Constants

  def decorate_data(diff)
    initialize_source_field(diff) if diff.key?(TICKET_SOURCE_MODEL.underscore.to_sym)
  end

private

  def initialize_source_field(diff)
    file_id = Account.current.ticket_source_field_from_cache.id
    return unless file_id.present?
    alter_mapper_data(file_id)
    file_id = "#{file_id.to_s}.txt".to_sym
    wrap_source_to_ticket_fields(diff, file_id)
  end

  def wrap_source_to_ticket_fields(diff, file_id)
    source_diff = {file_id=>{TICKET_SOURCE_MODEL.underscore.to_sym => diff.delete(TICKET_SOURCE_MODEL.underscore.to_sym)}}
    if diff.dig(TICKET_FIELD_MODEL.underscore.to_sym, OPERATION_MODIFIED)
      diff[TICKET_FIELD_MODEL.underscore.to_sym][OPERATION_MODIFIED].merge!(source_diff)
    else
      diff[TICKET_FIELD_MODEL.underscore.to_sym].merge!({OPERATION_MODIFIED => source_diff}) 
    end
  end

  def alter_mapper_data(file_id)
    file_name = Account.current.ticket_source_field_from_cache.label
    mapper_diff = {file_id => file_name }
    @mapper_data.key?(TICKET_FIELD_MODEL.underscore.to_sym) ? @mapper_data[TICKET_FIELD_MODEL.underscore.to_sym].merge!(mapper_diff) : @mapper_data[TICKET_FIELD_MODEL.underscore.to_sym] = mapper_diff
  end
end
