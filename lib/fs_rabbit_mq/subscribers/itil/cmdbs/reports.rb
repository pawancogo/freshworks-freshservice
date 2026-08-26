module FsRabbitMq::Subscribers::Itil::Cmdbs::Reports

  include FsRabbitMq::Constants 
                     

  PROPERTIES_TO_CONSIDER = [ :id, :ci_type_id, :impact, :account_id, :created_at, :updated_at,
                               :user_id, :department_id, :assigned_on, :agent_id, :author_id,
                               :author_type, :deleted, :disabled, :display_id, :trashed,
                               :location_id, :roots_ref_id, 
                               :depreciation_id, :salvage,
                               :associated_changes_count, :associated_problems_count,
                               :associated_releases_count, :associated_incidents_count,:group_id
                            ]

  #@REV: certain methods are repeated in almost 9 modules. Can be made meta.
  def mq_reports_cmdb_properties(action)
    to_rmq_json action
  end

  def mq_reports_subscriber_properties(action)
    { :model_changes => valid_changes } unless destroy_action?(action)
  end
  
  def mq_reports_valid(action)
    create_action?(action) || destroy_action?(action) || valid_changes.values.any?{|i|i.any?}
  end

  def mq_reports_msg_for_delete model_name=nil
    {
      asset_id: id,
      account_id: account_id,
      object: 'cmdb'
    }
  end

  def mq_factory_reports_valid publish_action
    true # #FR_TODO: To check and publish valid model changes (as per warehouse schema)
  end


  private
  
  def create_action?(action)
        action == "create"
  end
      
  def destroy_action?(action)
        action == "destroy"
  end
    
  def valid_changes
    
    @valid_changes ||= begin
    non_text_fields = []
    text_field_types = ["custom_text", "custom_paragraph"]
    @field_array = ci_type_path_fields
    
    (@field_array || []).each_with_index do |field,level|
       non_text_fields[level] = []
       field[:ci_field].each do |f|
        next if(f.col_type == "text")
        if ["integer","date","bigint","number","checkbox"].include? f.col_type
          non_text_fields[level]<<f.column_name
        elsif(f.field_type == "nested_field")
          f.nested_levels.each do |nf|
            non_text_fields[level]<<nf[:column_name]
          end
        elsif(f.col_type == "dropdown")
          non_text_fields[level]<<f.column_name
        end

       end
     end
       
    @asset_model_changes = {:ci => @model_changes}
    level_field_columns_hash.keys.each do |table_name|
      table = table_name.singularize
      if send(table)
        i = table.match(/[0-4]/)[0].to_i
        @asset_model_changes[i] =  send(table).model_changes 
      end
    end

    valid_data ={}
  
    @asset_model_changes.each do |level_field|
      if level_field[0].to_s == "ci" 
        valid_data[:ci] = level_field[1].select{|k,v| PROPERTIES_TO_CONSIDER.include?(k)} if level_field[1]
      else
        valid_data[level_field[0]] = level_field[1].select{|k,v| PROPERTIES_TO_CONSIDER.include?(k) ||  non_text_fields[level_field[0]].include?(k.to_s) }
      end
    end
    valid_data 


    end

  end
end