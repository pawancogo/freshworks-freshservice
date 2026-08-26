module Itil::Search::CustomReportsElasticSearchMethods
  def self.included(base)
    base.class_eval do
      extend ClassMethods
      base.send :include, InstanceMethods
    end
  end

  module InstanceMethods
  	def indexed_report_attributes
  		[:name,:description]
  	end

    private

  	def es_index_fields_changed?
      begin
        return es_model_changes
      rescue => e
        NewRelic::Agent.notice_error(e)
        true
      end
    end

      def es_model_changes
        return true if  model_changes && (indexed_report_attributes & model_changes.keys).any? 
        false
      end
  end

  module ClassMethods

    def search_es_report_docs(search_term,module_type,page,uuid = nil)
      exact_match = SearchUtil.es_exact_match?(search_term)
      begin
          search_reports_db(exact_match, module_type, search_term)
      rescue => e
        NewRelic::Agent.notice_error(e)
        []
      end
    end

    def search_default_ticket_reports(search_term = nil)
      if search_term.nil? #get all reports
        reports = get_featured_default_ticket_reports
      else #filter based on search term
        reports = get_featured_default_ticket_reports.select {|report| 
          report.any? {|s| 
            s.is_a?(String) and s.downcase.include? search_term.downcase 
          }
        }
      end
      
      reports.map {|result| 
        Itil::CustomReport.new({
          name: result[0], description: result[2], module_type: 1, 
          is_default: true, path: "#{result[1]}",
          is_old_report: true
        })
      }
    end

    #sets the path for itil custom reports
    def set_reports_path(reports_list) 
      reports_list.each do |item|
        item.path = Itil::CustomReports::Constants::ReportConstants::CUSTOM_REPORTS_PATH % {module_name: item.module_name ,item_id: item.id}
      end
      reports_list
    end

    def search(search_term, mod_name = nil,uuid = nil)
      result = []
      mod_types = get_module_types(mod_name)
      if mod_types.present?
        if search_term.present?
          result += search_es_report_docs(search_term,mod_types,nil,uuid)
        else
          result += filter_by_modules(Account.current.id, mod_types) || []
        end
      end
      set_reports_path(result)
    end


    def get_module_types(mod_name=nil)
      module_types  = []  
      if mod_name.present? 
        module_types = [get_module_key_by_name[mod_name]].compact
        if(mod_name.eql?("cmdb") and Account.current.features_included?(Itil::CustomReports::Constants::ReportConstants::MODULE_VS_FEATURE["contract"]))
          (module_types << [get_module_key_by_name["contract"]].compact).flatten!
        end
        if(mod_name.eql?("contract") and Account.current.features_included?(Itil::CustomReports::Constants::ReportConstants::MODULE_VS_FEATURE["cmdb"]))
          (module_types << [get_module_key_by_name["cmdb"]].compact).flatten!
        end
      else
        module_types = featured_report_modules.collect {|mod| mod[0]}
      end
      module_types
    end

    def search_reports_db(exact_match, module_type, search_term, page = 1)
      per_page = 100
      offset_num = per_page * (page.to_i - 1)
      whr_clause = where_clause(exact_match, module_type, search_term.downcase)
      Itil::CustomReport.where(whr_clause).limit(per_page).offset(offset_num).order('is_default' => 'desc', 'created_at' => 'asc').to_a
    end

    def where_clause(exact_match, module_type, search_term)
      if exact_match
        whr_clause = "(lower(name) = ? OR lower(description) = ?) AND module_type in (?)", "#{search_term}", "#{search_term}", module_type
      else
        whr_clause = "(lower(name) LIKE ? OR lower(description) LIKE ?) AND module_type in (?)", "%#{search_term}%", "%#{search_term}%", module_type
      end
      whr_clause
    end
  end

end
