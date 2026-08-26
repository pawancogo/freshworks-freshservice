class Itil::CustomReports::ConstantFactory


  #vel - We may need to move all these module specific constants yml files in future.
  
  class << self  
  	#Following hash table gives native entity by etl entity
  	@@filter_hash_table ||= {}
    @@field_hash_table  ||= {}
    @@date_hash_table   ||= {}
    @@properties_hash   ||= {}
    @@pre_selects_hash  ||= {}
    @@table_transformer_hash ||= {}
    @@graph_transformer_hash ||= {}
    @@post_fetch_transformer_hash ||= {}
    @@eager_load_field_hash  ||= {}
    @@future_date_fields ||= {}
    @@chart_class ||= {}
    @@native_hits ||= {}
    @@assoc_hits  ||= {}
    @@cache_hits  ||= {}
    @@eager_post_transforms ||= {}
    @@default_chart_metrics ||= {}
    @@anchored_fields ||= {}


    def get_native_filter_by_etl_fields(module_name)
      constant_value = @@filter_hash_table[module_name]
      constant_value.nil? ? set_native_filter_by_etl_fields(module_name) : constant_value 
    end

    def set_native_filter_by_etl_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::FILTER_TO_ETL_MAPPTING".constantize
      @@filter_hash_table[module_name] ||= constant
      constant
    end

  	def get_native_fields_by_etl_fields(module_name)
  		constant_value = @@field_hash_table[module_name]
  		constant_value.nil? ? set_native_fields_by_etl_fields(module_name) : constant_value 
    end

  	def set_native_fields_by_etl_fields(module_name)
  		constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::NATIVE_FIELDS_BY_ETL_FIELDS".constantize 
  		@@field_hash_table[module_name] ||= constant
  		constant
    end

    def get_date_fields_by_etl_fields(module_name)
      constant_value = @@date_hash_table[module_name]
      constant_value.nil? ? set_date_fields_by_etl_fields(module_name) : constant_value 
    end

    def set_date_fields_by_etl_fields(module_name)
      constant =  "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::DATE_FILTERS".constantize
      @@date_hash_table[module_name] ||= constant
      constant      
    end

    def get_properties_class(module_name)
      constant_value = @@properties_hash[module_name]
      constant_value.nil? ? set_properties_class(module_name) : constant_value 
    end

    def set_properties_class(module_name)
      constant = "Itil::CustomReports::#{module_name.capitalize}::#{module_name.capitalize}ReportProperties".constantize
      @@properties_hash[module_name] ||= constant
      constant
    end

    def get_preselected_fields(module_name)
      constant_value = @@pre_selects_hash[module_name]
      constant_value.nil? ? set_preselected_fields(module_name) : constant_value 
    end

    def set_preselected_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::PRE_SELECTED_FIELDS".constantize
      @@pre_selects_hash[module_name] ||= constant
      constant
    end

    def get_table_transformer_class(module_name)
      constant_value = @@table_transformer_hash[module_name]
      constant_value.nil? ? set_table_transformer_class(module_name) : constant_value 
    end

    def set_table_transformer_class(module_name)
      constant = "Itil::CustomReports::#{module_name.capitalize}::#{module_name.capitalize}TableTransformer".constantize
      @@table_transformer_hash[module_name] ||= constant
      constant
    end

    def get_graph_transformer_class(module_name)
      constant_value = @@graph_transformer_hash[module_name]
      constant_value.nil? ? set_graph_transformer_class(module_name) : constant_value 
    end

    def set_graph_transformer_class(module_name)
      constant = "Itil::CustomReports::#{module_name.capitalize}::#{module_name.capitalize}GraphTransformer".constantize
      @@graph_transformer_hash[module_name] ||= constant
      constant
    end

    def get_post_transform_special_fields(module_name)
      constant_value = @@post_fetch_transformer_hash[module_name]
      constant_value.nil? ? set_post_transform_special_fields(module_name) : constant_value 
    end

    def set_post_transform_special_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::POST_FETCH_TRANSFORMS".constantize
      @@post_fetch_transformer_hash[module_name] ||= constant
      constant
    end

    def get_eager_load_fields(module_name)
      constant_value = @@eager_load_field_hash[module_name]
      constant_value.nil? ? set_eager_load_fields(module_name) : constant_value 
    end
  
    def set_eager_load_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::EAGER_LOAD_FIELDS".constantize
      @@eager_load_field_hash[module_name] ||= constant
      constant
    end

    def get_future_date_fields(module_name)
      constant_value = @@future_date_fields[module_name]
      constant_value.nil? ? set_future_date_fields(module_name) : constant_value 
    end
  
    def set_future_date_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::FUTURE_DATE_FIELDS".constantize
      @@future_date_fields[module_name] ||= constant
      constant
    end

    def get_chart_class(chart_type)
      constant_value = @@chart_class[chart_type]
      constant_value.nil? ? set_chart_class(chart_type) : constant_value
    end

    def set_chart_class(chart_type)
      reformed_name = Itil::CustomReports::Constants::ReportConstants::CHART_TYPE_SYM_BY_CLASS[chart_type]
      constant = "Itil::CustomReports::Chart::#{reformed_name}".constantize 
      @@chart_class[chart_type] ||= constant  
      constant
    end

    def get_native_hit_fields(module_name)
      constant_value = @@native_hits[module_name]
      constant_value.nil? ? set_native_hit_fields(module_name) : constant_value 
    end


    def set_native_hit_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::NATIVE_HITS".constantize
      @@native_hits[module_name] ||= constant
      constant
    end


    def get_assoc_hit_fields(module_name)
      constant_value = @@assoc_hits[module_name]
      constant_value.nil? ? set_assoc_hit_fields(module_name) : constant_value 
    end


    def set_assoc_hit_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::ASSOC_HITS".constantize
      @@assoc_hits[module_name] ||= constant
      constant
    end

    def get_cache_hit_fields(module_name)
      constant_value = @@cache_hits[module_name]
      constant_value.nil? ? set_cache_hit_fields(module_name) : constant_value 
    end


    def set_cache_hit_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::CACHE_HITS".constantize
      @@cache_hits[module_name] ||= constant
      constant
    end

    def get_eager_post_transform_fields(module_name)
      constant_value = @@eager_post_transforms[module_name]
      constant_value.nil? ? set_eager_post_transform_fields(module_name) : constant_value 
    end


    def set_eager_post_transform_fields(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::POST_FETCH_TRANSFORMS".constantize
      @@eager_post_transforms[module_name] ||= constant
      constant
    end


    def get_default_chart_metrics(module_name)
      constant_value = @@default_chart_metrics[module_name]
      constant_value.nil? ? set_default_chart_metrics(module_name) : constant_value 
    end


    def set_default_chart_metrics(module_name)
      constant = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::DEFAULT_CHART_METRICS".constantize
      @@default_chart_metrics[module_name] ||= constant
      constant
    end
    

    def get_anchored_fields(module_name)
      constant_value = @@anchored_fields[module_name] || set_anchored_fields(module_name)
      if module_name.eql?("cmdb") && Asset::CiTypeToAssetType.is_assets_enabled?
        constant_value_dup = constant_value.deep_dup
        constant_value_dup[:by_display][:display_id] = 'Asset-'
        constant_value_dup
      else
        constant_value
      end
    end

    def set_anchored_fields(module_name)
      anchored_fields = "Itil::CustomReports::Constants::#{module_name.capitalize}Constants::ANCHORED_FIELDS".constantize
      constant = { 
        :by_path    => Hash[anchored_fields.map{|i| [i[0],i[1]]}],
        :by_display => Hash[anchored_fields.map{|i| [i[0],i[2]]}],
        :by_fetcher => Hash[anchored_fields.map{|i| [i[0],i[3]]}]
      }
      @@anchored_fields[module_name] ||= constant
      constant
    end
    
  end  
end
