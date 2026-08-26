# frozen_string_literal: true

class Export::CustomReports::Helpers::AttributeMapperFactory
  class << self
    def create_attribute_mapper(module_name, optional_params = nil)
      case module_name
      when 'cmdb'
        return  Export::CustomReports::AttributeMapper::CmdbAttributeMapper.new
      when 'ticket'
        return  Export::CustomReports::AttributeMapper::TicketAttributeMapper.new(optional_params)
      when 'change'
        return  Export::CustomReports::AttributeMapper::ChangeAttributeMapper.new
      else
        raise 'Invalid custom report'
      end
    end
  end
end
