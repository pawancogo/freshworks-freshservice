module DataTableUtil
  
  class DataTableFormatter            
    
    def initialize(item)
      @item = item
    end

    def format
      data_table_headers.each_with_object({}) { |(k,v),data| data[k] = send(v) || "-"}    
    end

    def data_table_headers
      {}
    end
  end
# Template class - Inherit from this and implement scoper,orderer,formatter,inclusions
  class DataTableData
    
    def initialize(args)
      @account = args[:account]
      @args = args
      data_params = []
      data_params << order(args[:params][:iSortCol_0],args[:params][:sSortDir_0]) if args[:params][:iSortCol_0] && args[:params][:sSortDir_0]
        
      data_params << DataTableData.page(args[:params][:iDisplayStart],args[:params][:iDisplayLength]) if args[:params][:iDisplayStart] && args[:params][:iDisplayLength]
      data_params << inclusions
      @data_params = data_params.inject(&:merge!)
    end

    def get_data
      items = scoper.joins(@data_params.delete(:joins)).includes(@data_params.delete(:include)).where(@data_params.delete(:conditions)).order(@data_params.delete(:order))
      items = items.select(@data_params.delete(:select)) if @data_params[:select]
      items = items.paginate(@data_params)
      data = datatable_array(items)
      data << items.total_entries
      data
    end

    def scoper
    end

    #Implement index_column_mapping method with the required mappings - can be either hash or array based on need
    def order(order_column,order_direction)
      order_column = order_column.to_i - 1
      index_column_mapping[order_column] ? {:order => "#{index_column_mapping[order_column]} #{order_direction}"} : {}
    end

    def index_column_mapping
      {}
    end

    def inclusions
      {}
    end

    def formatter(item)
      DataTableFormatter.new(item)
    end
        
    def datatable_array items       
      items.inject([]){ |arr,item| 
        arr << formatter(item).format
      }            
    end

    def self.page(display_start,display_length)      
      page = ((display_start.to_i/display_length.to_i) + 1)
      {:page => page,:per_page => display_length}
    end
  end
end

  