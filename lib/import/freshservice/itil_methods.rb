module Import::Freshservice::ItilMethods   
   include Import::CommonFunctions
   include Import::DeltaMigrationMethods
   URL_REGEX = /^http(?:s)?\:\/\//
   def get_custom_hash(custom_xml)
      cf_hash = Hash.from_xml((custom_xml.match /(<custom_field>.*<\/custom_field>)/m).captures[0])
        cfields = cf_hash["custom_field"]
        custom_hash = {}
        unless cfields == "\n    " #no custom fields case
          cfields.each do |k,v| 
            fd_id = (k.match /(\d*$)/).captures[0]
            fs_account_id = @current_account.id
            fs_tag = k.sub fd_id,fs_account_id.to_s
            custom_hash[fs_tag] = v #hash of freshservice custom field tag => custom field value
          end
        end
      custom_hash
   end

   def problem_status_name_id_mapping
        status_name_id_map_hash = {}
        @current_account.problem_statuses.each do |status|
         status_name_id_map_hash[status.name] = status.status_id
        end
        status_name_id_map_hash
   end

   def change_status_name_id_mapping
        status_name_id_map_hash = {}
        @current_account.change_statuses.each do |status|
         status_name_id_map_hash[status.name] = status.status_id
        end
        status_name_id_map_hash
   end

   def release_status_name_id_mapping
        status_name_id_map_hash = {}
        @current_account.release_statuses.each do |status|
         status_name_id_map_hash[status.name] = status.status_id
        end
        status_name_id_map_hash
   end


   def find_problem_status(status_name)
        @status_mapping ||= problem_status_name_id_mapping
        @status_mapping[status_name]
   end

   def find_change_status(status_name)
       @change_mapping ||= change_status_name_id_mapping
       @change_mapping[status_name]
   end

   def find_release_status(status_name)
       @release_mapping ||= release_status_name_id_mapping
       @release_mapping[status_name]
   end

   def find_problem_priority(priority_name)
   	 Itil::ProblemConstants::PRIORITY_KEYS_BY_NAME[priority_name.downcase]
   end

   def find_change_priority(priority_name)
      Itil::ChangeConstants::PRIORITY_KEYS_BY_NAME[priority_name.downcase]
   end

   def find_release_priority(priority_name)
      Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[priority_name.downcase.to_sym]
   end


   def find_problem_impact(impact_name)
   	 Itil::ProblemConstants::IMPACT_KEYS_BY_NAME[impact_name.downcase]
   end

   def find_change_impact(impact_name)
      Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[impact_name.downcase.to_sym]
   end

   def find_release_impact(impact_name)
      Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[impact_name.downcase.to_sym]
   end

   def find_change_type(name)
      Itil::ChangeConstants::TYPE_KEYS_BY_NAME[name.downcase]
   end

   def find_release_type(name)
      Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[name.downcase.to_sym]
   end

   def find_change_risk_type(name)
      Itil::ChangeConstants::RISK_KEYS_BY_NAME[name.downcase]
   end

   def get_child_entity(model, entity)
    Import::Constants::PCR.include?(model.to_s) ? entity : entity.send(model)
   end

   def model_name(entity)
    entity.class.to_s.demodulize
   end

   def save_attachments(url, file_name, model, item_id, entity = nil)
    if entity
        parent = entity
        entity = get_child_entity(model, entity) # incase of symptoms, impacts, backout plans...
    end
    if entity && file_name.present? && entity.attachments.find_by(content_file_name: file_name)
        FsLogger.import("Attachment skipped as it already exists with file_name: #{file_name} for #{model} in #{model_name(parent)} with import-ID: #{parent.import_id} in ws: #{@current_context&.name}")
        return
    end
   BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'attachments_queued')
    url = URI::DEFAULT_PARSER.escape(url).gsub('%25',"%")
    attachment_import_params = { item_id: item_id, attachment_url: url, filename: file_name,
      model: model, account_id: @current_account.id, username: nil, password: nil, source: 'freshservice'.freeze
    }
    attachment_import_params.merge!({ workspace_name: @current_context.name })
    SidekiqWorker.enqueue( Import::Zen::ZendeskAttachmentImport, attachment_import_params)

   end


   def convert_inline_images  body
    return "-" if body.blank?
    desc_html = Nokogiri::HTML(CGI.unescapeHTML(body))
    desc_html.search('img').each do |img_tag|
      if URL_REGEX.match img_tag['src']
          image_url = "#{img_tag['src']}"
          begin
            filename = File.basename(URI.parse(image_url).path)
            file = RemoteFile.new(image_url,nil,nil,filename)
            attachment = @current_account.attachments.build(
                                                          :content => file, 
                                                          :description => "public",
                                                          :attachable_type => "Image Upload", 
                                                          :account_id => @current_account.id
                                                          )
            attachment.save!
            img_tag['src'] = attachment.inline_url
          rescue => e
            NewRelic::Agent.notice_error(e, { :account_id => @current_account.id, :image_url => image_url} )
          end
        
      end
    end
   desc_html.to_s
  end
end