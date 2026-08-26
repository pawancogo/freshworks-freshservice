# encoding: utf-8
module Import::Zen::FileUtil
  
  include Itil::RedisKeys
  include Redis::AlertRedis
  include Import::CommonFunctions
  def extract_zendesk_zip(file_url, username, api_key)
      puts "extract_zen_zip :: curr time:: #{Time.now}" 
      begin
        file = Paperclip.io_adapters.for(@current_account.zendesk_import.attachments.first.content)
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
        import_files = ['ticket_fields.json'] # API V2 supports only JSON not xml
        import_file(@out_dir, import_files, file_url, username, api_key)
        delete_zip_file
      rescue => e
        NewRelic::Agent.notice_error(e)
        raise e
      ensure
        file.close
        file.unlink
      end  
      return @out_dir
  end

  def delete_zip_file
    zip_file_name = "/tmp/import/files/#{@upload_file_name}"
    FileUtils.rm_rf zip_file_name
  end

  def import_file(base_dir, files, zendesk_url, usr_name, api_key)
    zendesk_url = zendesk_url + '/' unless zendesk_url.ends_with?('/')

    files.each do |file_name|
      url = zendesk_url + Import::Constants::ZD_API_VERSION + '/' + file_name
      file_path = File.join(base_dir, file_name)
      url = URI.parse(url)
      req = Net::HTTP::Get.new(url.request_uri)
      req.basic_auth "#{usr_name}/token", api_key # API-key Authentication
      http = Net::HTTP.new(url.host, url.port)
      http.use_ssl = true if url.scheme == 'https' # SSL (Secure-Socket-Layer) for secure connection & data protection
      res = http.start { |http| http.request(req) }
      case res
      when Net::HTTPSuccess, Net::HTTPRedirection
         File.open(file_path, 'wb') { |f| f.write(res.body) }
      else
        FsLogger.import("Unable to connect zendesk :: #{res.body}")
        NewRelic::Agent.notice_error("#{res.body}")
        raise ArgumentError, "Unable to connect zendesk :: #{res.body}"
      end
    end
  end

def handle_error(message)
     BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,@current_account.id)
     BaseRedis::SpamWatcher.remove_key(field_mapping_key('zendesk'))
     @current_account.zendesk_import.destroy 
     delete_zip_file
     email_params = {user:  @current_user, domain: params[:domain], message: message, import_type: :Zendesk}
     Admin::DataImportMailer.import_error_email(email_params).deliver_custom
     FileUtils.remove_dir(@out_dir,true) 
     delete_fiter_params @current_account.id
end

def handle_format_error
     BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,@current_account.id)
     @current_account.zendesk_import.destroy
     delete_zip_file
     email_params = {:user => @current_user, :domain => params[:domain]}
     Admin::DataImportMailer.import_format_error_email(email_params).deliver_custom
     FileUtils.remove_dir(@out_dir,true)   
     delete_fiter_params @current_account.id
end
 
def send_success_email
    puts "sending success email"
    email = "shihab@freshdesk.com" # Right now we are sending the mail to shihab to monitor
    email_params = {:email => email, :domain => params[:domain]}
    Admin::DataImportMailer.import_email(email_params).deliver_custom
end
   
def delete_import_files base_dir
    FileUtils.remove_dir(base_dir,true)  
end
  
end