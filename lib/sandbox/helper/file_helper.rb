module Sandbox::Helper::FileHelper

  def write_to_file(file_name,content,path)
    FileUtils.mkdir_p(path) unless File.exist?(path)
    begin
      File.open("#{path}/#{file_name}.txt", "w") { |f| f.puts content }
    rescue => e
      Rails.logger.info "this file does not exists file_name #{file_name} and path is #{path}"
      raise e
    end
  end

  def create_directory path
    FileUtils.mkdir_p path
  end

  def change_directory path
    Dir.chdir path
  end

  def remove_directory dir_name
    return unless dir_exist?(dir_name)
    change_directory Rails.root
    FileUtils.remove_dir(dir_name, force: true)
  end

  def empty_directory dir_name
    FileUtils.rm_rf(Dir["#{dir_name}/*"],secure: true) if dir_exist?(dir_name)
  end

  def get_sb_root_folder
    "#{Rails.root}/#{SandboxConfig[Rails.env]["dump_folder"]}"
  end

  def get_sb_path(account_id, workspace_id = nil)
    if workspace_id.present?
      "#{get_sb_root_folder}/#{account_id}/#{workspace_id}"
    else
      "#{get_sb_root_folder}/#{account_id}"
    end
  end

  def get_sb_repo_path
    SandboxConfig[Rails.env]["repo_url"].split('//').last
  end

  def get_sb_repo_name
    SandboxConfig[Rails.env]["repo_url"].split('/').last
  end

  def file_count path
  	Dir[File.join(path, '**', '*')].count { |file| File.file?(file) }
  end

  def empty_dir? path
     Dir.entries(path).size <= 2 
  end

  def dir_exist? dir_name
    File.exist?(dir_name)
  end

  def diff_content_path(acc_id, sb_acc_id, type = nil, workspace_display_id = nil)
    type = "diff" unless type
    if workspace_display_id.present?
      "#{SandboxConfig[Rails.env]["dump_folder"]}/#{acc_id}/#{type}_#{acc_id}_#{sb_acc_id}_#{workspace_display_id}.yml"
    else
      "#{SandboxConfig[Rails.env]["dump_folder"]}/#{acc_id}/#{type}_#{acc_id}_#{sb_acc_id}.yml"
    end
  end

  def sync_diff_path(id, prod_account_id, workspace_id)
    "#{id}_#{prod_account_id}_#{workspace_id}.yml"
  end
end
