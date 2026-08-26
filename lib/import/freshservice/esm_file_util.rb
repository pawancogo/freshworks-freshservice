# frozen_string_literal: true
module Import
  module Freshservice
    module EsmFileUtil
  include Import::Freshdesk::FileUtil

  def esm_extract_zip(workspace_name)
    Rails.logger.debug "extract_freshservice_zip_#{workspace_name} :: curr time:: #{Time.now.getlocal}"
    begin
      file = Paperclip.io_adapters.for(Account.current.safe_send('freshservice_import').attachments.first.content)
      zf = get_zip_file(file, workspace_name)
      random_folder_id = UUIDTools::UUID.timestamp_create.hexdigest
      @out_dir = "/tmp/import/files/extract/#{random_folder_id}"
      FileUtils.mkdir_p @out_dir
      result_hash = { base_dir: @out_dir }
      result_hash[:workspaces] = zf.glob('*').collect { |zip_file| zip_file.name.split("/").first } if workspace_name.eql?(Account.current.global_workspace_from_cache.name)
      zf.glob("#{workspace_name}/*").each do |zip_file|
        fpath = File.join(@out_dir , File.basename(zip_file.name))
        FileUtils.rm_f(fpath) if File.exist?(fpath)
        zf.extract(zip_file, fpath)
      end
    rescue => e
      FsLogger.import("Freshservice to Freshservice Import  Failed due to error in #{workspace_name} extract zip -> #{e.message},#{e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e)
      raise e
    ensure
      file.close
      file.unlink
      delete_zip_file
    end
    return result_hash
  end

  def get_zip_file(file, ws_name = nil)
    @upload_file_name = "#{file.original_filename.gsub('.zip', '')}_#{ws_name}.zip"
    temp_loc = "/tmp/import/files"
    FileUtils.mkdir_p temp_loc if !File.exist?(temp_loc)
    zip_file_name = File.join(temp_loc, @upload_file_name)
    File.open(zip_file_name , "wb") { |f| f.write(file.read) }
    Zip::File.open(zip_file_name)
  end
    end
  end
end
