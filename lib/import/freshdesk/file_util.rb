#encoding: utf-8
module Import::Freshdesk::FileUtil
  include Itil::RedisKeys
  include Redis::AlertRedis
  include Import::CommonFunctions
  def extract_zip(source = 'freshdesk', fields_mapping_opted = false)
    Rails.logger.debug "extract_#{source}_zip :: curr time:: #{Time.now}" 
    begin
      file = Paperclip.io_adapters.for(@current_account.safe_send("#{source}_import").attachments.first.content)
      @upload_file_name = file.original_filename
      zip_file_name = "/tmp/import/files/#{@upload_file_name}"
      @out_dir = "/tmp/import/files/extract/#{@upload_file_name.gsub('.zip','')}"
      FileUtils.mkdir_p @out_dir
      File.open(zip_file_name , "wb") do |f|
        f.write(file.read)
      end
      @file_list = Array.new       
      zf = Zip::File.open(zip_file_name)
    
      zf.each do |zip_file|        
        report_name = File.basename(zip_file.name).gsub('zip','xml')
        fpath = File.join(@out_dir , report_name)    
      
        if(File.exist?(fpath))
          FileUtils.rm_f(fpath)
        end
        zf.extract(zip_file, fpath)
        file_det = Hash.new
        file_det["file_name"] = report_name
        file_det["file_path"] = fpath
        @file_list.push(file_det)
      end
      create_custom_field_files(@out_dir) if (source.eql?('freshdesk')) && (!fields_mapping_opted) # Skipping fields file creation if manual mapping opted
      delete_zip_file
    rescue => e
      FsLogger.import("#{source} to Freshservice Import  Failed due to error in extract zip -> #{e.message},#{e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e)
      raise e
    ensure
      file.close
      file.unlink
    end  
    return @out_dir
end


def create_custom_field_files(base_dir)
    file_name = "ticket_fields.xml"
    freshdesk_url = params[:freshdesk][:url]
    api_key = params[:freshdesk][:api_key]

    freshdesk_url = freshdesk_url+'/' unless freshdesk_url.ends_with?('/')
    freshdesk_url = freshdesk_url.sub(/^http:/,'https:')

    url = freshdesk_url + file_name
    file_path = File.join(base_dir, file_name)
    url = URI.parse(url)
    req = Net::HTTP::Get.new(url.request_uri)
    req.basic_auth api_key, "" # second argument is just a place-holder string
    http = Net::HTTP.new(url.host, url.port)
    http.use_ssl = true # if url.scheme == 'https' # Scheme condition not needed as we're replacing HTTP with HTTPS protocol
    res = http.start { |http| http.request(req) }
    case res
    when Net::HTTPSuccess
       File.open(file_path, 'w') {|f| f.write(res.body.force_encoding("utf-8")) }
    when Net::HTTPRedirection
      FsLogger.import("Redirection response from Freshdesk while accessing ticket_fields :: #{res.body}")
      raise ArgumentError, "Unable to connect Freshdesk while accessing ticket_fields due to HTTPRedirection :: #{res.body}"
    else
      FsLogger.import("Unable to connect freshdesk :: #{res.body}")
      NewRelic::Agent.notice_error("#{res.body}")
      raise ArgumentError, "Unable to connect freshdesk :: #{res.body}"
    end
end

def delete_zip_file
    zip_file_name = "/tmp/import/files/#{@upload_file_name}"
    Dir.chdir Rails.root
    FileUtils.rm_rf zip_file_name
end
  

def handle_error(message,source = 'freshdesk')
     BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,@current_account.id)
     @current_account.safe_send("#{source}_import").destroy
     delete_zip_file
     email_params = { user: @current_user, domain: params[:domain], message: message, import_type: :Freshdesk }
     Admin::DataImportMailer.import_error_email(email_params).deliver_custom
     FileUtils.remove_dir(@out_dir,true) 
     delete_fiter_params @current_account.id
end

def handle_format_error(source = 'freshdesk') 
     BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,@current_account.id)
     @current_account.safe_send("#{source}_import").destroy
     delete_zip_file
     email_params = {:user => @current_user, :domain => params[:domain]}
     Admin::DataImportMailer.import_format_error_email(email_params).deliver_custom
     FileUtils.remove_dir(@out_dir,true)
     delete_fiter_params @current_account.id
end
   
def delete_import_files base_dir
    FileUtils.remove_dir(base_dir,true)  
end  

end
