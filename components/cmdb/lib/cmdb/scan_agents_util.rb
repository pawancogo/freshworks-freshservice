module Cmdb::ScanAgentsUtil
  
  include DataTableUtil
  include Cmdb::Discovery::Constants


  def manifest_src(agent_type)
    "#{Cmdb::ProbeDetails.const_get("#{agent_type}_agent_folder".upcase)}/#{Cmdb::ProbeDetails.const_get("#{agent_type}_agent_folder".upcase)}-manifest.json"
  end

  def cdn_manifest_src(agent_type)
    "#{Cmdb::ProbeDetails::AGENT_FOLDER}/#{Cmdb::ProbeDetails.const_get("#{agent_type}_manifest".upcase)}"
  end

  def agent_src(agent_type)
    "#{Cmdb::ProbeDetails.const_get("#{agent_type}_agent_folder".upcase)}/#{manifest_content(agent_type)['ProductName'].gsub(' ','-')}-#{latest_agent_version(agent_type)}.#{INSTALLERS[agent_type]}"
  end

  def cdn_agent_src(agent_type)
    "#{Cmdb::ProbeDetails::AGENT_FOLDER}/#{Cmdb::ProbeDetails.const_get("#{agent_type}_installer".upcase)}-#{cdn_latest_agent_version(agent_type)}.#{INSTALLERS[agent_type]}"
  end

  def manifest_content(agent_type)
    @manifest_data ||= JSON.parse(CloudAdapter::Storage.read(manifest_src(agent_type), Cmdb::ProbeDetails::BUCKET))
  end

  def cdn_manifest_content(agent_type)
    # if https used, staging environment's CDN will through SSL error since the certificate is not configured.
    @cdn_manifest_content ||= begin
      JSON.parse(URI.open("https://#{Cmdb::ProbeDetails::CDN_ENDPOINT}/#{cdn_manifest_src(agent_type)}").read)
    end
  end

  def latest_agent_version(agent_type)
    manifest_content(agent_type)['ProductVersion']
  end

  def cdn_latest_agent_version(agent_type)
    manifest = cdn_manifest_content(agent_type)
    (manifest["AvailableTo"] == "*" || manifest["AvailableTo"].include?(current_account.full_domain.split(".").first)) ? manifest["ProductVersion"] : manifest["OldVersion"]
  end

  def agent_queued?(agent_id)
      key = Redis::RedisKeys::SEARCH_KEY % { :account_id => current_account.id, :klass_name => Itil::ScanAgent, :id => agent_id }
      Search::Job.check_in_queue key
  end

  class ScanAgentsSearchData

    DEFAULT_SORT_BY = 'name'.freeze
    SORTABLE_COLUMNS = %w(name user_name operating_system scan_agent_updated_at).freeze
    
    def initialize(args)
      @args = args
      @account = args[:account]
      @data_params = args[:params]
      @page_params = DataTableUtil::DataTableData.page(@data_params[:iDisplayStart],@data_params[:iDisplayLength])
    end

    def get_data
      items = []
      begin
        results = search_in_es
        items = datatable_array(results)
        items.push(results.total_entries)
      rescue => e
        Rails.logger.error("Error while Searching asset \n#{e.message}\n#{e.backtrace.join("\n")}")
        NewRelic::Agent.notice_error(e,{:account_id => @account.id, 
          :message => "Error in ES in ci fetch"})
        return ScanAgentsData.new(@args).get_data
      end
      items
    end

    def datatable_array config_items       
      config_items_dt_array = config_items.inject([]){ |arr,ci| 
        arr << ScanAgentDataFormatter.new(ci.scan_agent,ci,@args[:view_context]).format
      }            
    end

    def search_in_es
      inclusions =  ScanAgentsData::SCAN_AGENTS_INCLUDES << :scan_agent
      exact_match = SearchUtil.es_exact_match?(@data_params[:sSearch])
      account_id = Account.current.id
      per_page = @page_params[:per_page]
      page = @page_params[:page]
      sort_column = SORTABLE_COLUMNS.include?(@data_params[:iSortCol_0_name]) ? @data_params[:iSortCol_0_name] : DEFAULT_SORT_BY
      user = User.current
      params = { 
        search_term: @data_params[:sSearch],
        account_id: account_id,
        request_id: UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: sort_column, 
        sort_direction: @data_params[:sSortDir_0],
        from: per_page * (page.to_i - 1)
      }
      context = 'discovery_search'
      params[:sort_by_string] = true if sort_column != 'scan_agent_updated_at'
      params[:scan_agent_active_time] = ScanAgentsFilter.active_agent_time if @data_params[:scan_agent_filter].to_i == ScanAgentsFilter::AGENT_FILTER.index("active")
      params[:scan_agent_inactive_time] = ScanAgentsFilter.active_agent_time if @data_params[:scan_agent_filter].to_i == ScanAgentsFilter::AGENT_FILTER.index("inactive")
      params[:freshquery] = Workspace::PermissibleQuery::AssetsGlobalSearch.build(user).to_s
      Search::V2::QueryHandler.new({
        account_id:   account_id,
        context:      context,
        exact_match:  @exact_match,
        es_models:    { 'configitem' => { model: 'Cmdb::ConfigItem', associations: inclusions } },
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ['configitem'],
        es_params:    params
      }).query_results
    end
  end

  class ScanAgentsData < DataTableData

    SCAN_AGENTS_INCLUDES = [ :user, :ci_type, :cmdb_ci_level_0_field, :cmdb_ci_level_1_field ]
    INDEX_VS_COLUMN = ["cmdb_config_items.name","users.name","cmdb_ci_level_1_fields.string_ci_01","itil_scan_agents.updated_at"]      


    def initialize(args)
      super(args)
      filter_id = args[:params][:scan_agent_filter]
      filter = ScanAgentsFilter.new(filter_id).filter(args[:params][:sSearch])
      @data_params.merge!(filter)
    end

    def scoper
      @account.scan_agents.permissible_through_config_items(User.current)
    end

    def inclusions
      {:include => {:config_item => SCAN_AGENTS_INCLUDES}}
    end
    
    def formatter(scan_agent)
      ScanAgentDataFormatter.new(scan_agent,scan_agent.config_item,@args[:view_context])
    end

    def index_column_mapping
      INDEX_VS_COLUMN
    end
  end

  class ScanAgentDataFormatter < DataTableFormatter    

    DATA_TABLE_HEADERS = {
      "id" => "id",
      I18n.t('scan_agent.machine_name') => 'machine_name',
      I18n.t('portal.assets.asset_type') => 'asset_type',
      I18n.t('cmdb.items.asset_state') => 'asset_state_name',
      I18n.t('scan_agent.version') => 'version',
      I18n.t('scan_agent.last_sync') => 'last_sync',
      I18n.t('ci_type_fields.default_os') => 'os_type',
      I18n.t('scan_agent.used_by') => 'used_by',
      I18n.t('js_translations.cmdb.serial_number') => 'serial_number',
    }

    def initialize(agent,config_item,view_context)
      @scan_agent = agent
      @ci = config_item
      @view_context = view_context
    end

    def data_table_headers
      DATA_TABLE_HEADERS
    end

    private

    def id
      {:id => @scan_agent.id , :uninstalled => @scan_agent.uninstalled}
    end

    def machine_name
      if @ci
        {:id => @ci.display_id , :machine_name => @ci.name}
      else
        {:id => "#" , :machine_name => "None"}
      end
    end

    def serial_number
      @ci.cmdb_ci_level_0_field.send("#{Cmdb::CiLevel_0Field.serial_number_field}") if @ci&.hardware? && @ci&.cmdb_ci_level_0_field.present?
    end

    def asset_type
      @ci&.ci_type&.label
    end

    def asset_state_name
      val = @ci.cmdb_ci_level_0_field.send("#{Cmdb::CiLevel_0Field.asset_state_field}") if @ci&.hardware? && @ci&.cmdb_ci_level_0_field.present?
      return if val.blank?
      asset_state_name_by_state_id[val]
    end

    def asset_state_name_by_state_id
      asset_state_name_by_state_id = RequestStore.read(:asset_state_name_by_state_id)
      return asset_state_name_by_state_id if asset_state_name_by_state_id.present?
      asset_state_name_by_state_id = Account.current.ci_asset_states.pluck(:state_id, :name).each_with_object({}) do |res, hash|
        hash[res[0]] = res[1]
      end
      RequestStore.store[:asset_state_name_by_state_id] = asset_state_name_by_state_id
      asset_state_name_by_state_id
    end

    def os_type
      @ci&.operating_system
    end

    def used_by
      @ci&.used_by
    end

    def last_sync    
      @view_context.formated_date(@scan_agent.updated_at)
    end

    def version
      @scan_agent&.version
    end
  end

  class ScanAgentsFilter
    
    AGENT_FILTER = ["all","active","inactive"].freeze
    ACTIVE_AGENT_DAYS = 14    

    def initialize(filter)    
      @filter_id =  filter.to_i # can be 0,1,2
    end

    def filter(search_term=nil)
      send("#{AGENT_FILTER[@filter_id]}")
      get_join_conditions
      if search_term.present?      
        @conditions << " AND cmdb_config_items.name like ?"
        @values << "%#{search_term}%"
      end
      {:conditions => Array(@conditions).push(*@values),:joins => @joins}
    end

    private

    def all
      @conditions = "(itil_scan_agents.status != ? OR itil_scan_agents.status is NULL) AND itil_scan_agents.uninstalled = ?"
      @values = [Itil::ScanAgent::STATUS_CODES[:uninstalled_successfully], false]
    end

    def active    
      condition = " AND itil_scan_agents.updated_at >= ?"
      construct_other_filters(condition,ScanAgentsFilter.active_agent_time)
    end

    def inactive           
      condition = " AND itil_scan_agents.updated_at < ?"
      construct_other_filters(condition,ScanAgentsFilter.active_agent_time)
    end

    def construct_other_filters(condition,value)
      all          
      @conditions << condition
      @values << value
    end

    def get_join_conditions
      @joins = 'INNER JOIN cmdb_ci_level_1_fields on cmdb_config_items.id = cmdb_ci_level_1_fields.config_item_id
        and cmdb_config_items.account_id = cmdb_ci_level_1_fields.account_id
      LEFT OUTER JOIN users on cmdb_config_items.user_id = users.id
        and cmdb_config_items.account_id = users.account_id'
    end

    def self.active_agent_time
      ACTIVE_AGENT_DAYS.days.ago
    end
  end
end
