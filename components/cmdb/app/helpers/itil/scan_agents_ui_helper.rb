module Itil::ScanAgentsUiHelper

  include Cmdb::ScanAgentsUtil

  def filter_options
	  options = []      
    ScanAgentsFilter::AGENT_FILTER.each_with_index do |v,i|      
      options << ["#{t('scan_agent.' + v.to_s)}",i.to_s]
    end
    options
  end

  def table_headers
  	ScanAgentDataFormatter::DATA_TABLE_HEADERS.keys.inject([]) do |arr, k|
  		arr << {"mData" => k }
  	end
  end
end
