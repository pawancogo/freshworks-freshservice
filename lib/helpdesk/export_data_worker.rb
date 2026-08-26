class Helpdesk::ExportDataWorker < Struct.new(:params)
  include HashUtil
  include SecurityNotification
  include Export::Util

  def perform
    begin
      @current_account = Account.fetch_by_full_domain(params[:domain])
      @current_account.make_current
      current_context = Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id]]
      current_context.make_current
      model = User.find_by(email: params[:email])
      @data_export = @current_account.data_exports.data_backup[0]
      remove_hash_values(remove_account_level_key: false)
      Current::AttachmentUrlExtension.enable_url_extension! if Account.current.extended_attachment_expiry?
      @data_export.started!
      @out_dir = "#{Rails.root}/tmp/#{@current_account.id}"
      @out_dir = "#{@out_dir}/#{Workspace.current.name}"
      zip_file_path = File.join("#{Rails.root}/tmp/","#{@current_account.id}.zip") 
      
      delete_zip_file zip_file_path #cleaning up the directory
      FileUtils.mkdir_p @out_dir

      export_data
    rescue => e
      error_msg = e.message + "\n" + e.backtrace.join("\n")
      @data_export.failure!(error_msg)
      remove_hash_values
      NewRelic::Agent.notice_error(e)
      DataExportMailer.data_export_failure({
        subject: "Data Export Failed for Account id: #{@current_account.id}. Pod details: #{PodConfig['CURRENT_POD']}",
        to: Helpdesk::EMAIL[:fsdevopsemail],
        content: "Export failed for account_id: #{@current_account.id}.\nPod details: #{PodConfig['CURRENT_POD']}.\nError message: #{error_msg}"
      }).deliver_custom
      DataExportMailer.data_export_failure({
        from: Helpdesk::EMAIL[:from],
        subject: "Data Export Failed for #{params[:domain]}",
        to: params[:email],
        content: "Hi #{model.name},\n\nData Export failed due to some internal error(s).\nWe are looking into it.\nRegards,\nSupport.\n"
      }).deliver_custom
    end
    Workspace.reset_current
    Account.reset_current_account
  end


  def attachment_attributes(zip_file_path)
    filename = zip_file_path.split('/').last
    { :content_file_name => filename,
      :content_content_type => "application/octet-stream",
      :content_file_size =>  File.size(zip_file_path),
      :attachable_id => @data_export.id,
      :description => "export_data", 
      :attachable_type => "DataExport"
    }
  end
  
  def delete_zip_file(zip_file_path)
    # Delete the Zip file and the Directory if exists
    if(File.exist?(@out_dir))
      FileUtils.remove_dir(@out_dir,true)
      FileUtils.rm_f(zip_file_path)
    end
  end

  
  def zip_all_files(zip_file_path) 
    Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
      file_list = Dir.glob(@out_dir+"/*")
      file_list.each do |file|
        zipfile.add(File.basename(file),file)
      end
    end
  end
  
  def export_solutions_data
     solution_categories = Workspace.current.solution_categories.all
     # Article model to_xml is simply discarding include hash, so whatever we are passing inside articles (include,except..etc will be discarded.)
     xml_output = solution_categories.to_xml(:include => {:folders => {:include => :articles }})
     write_to_file("Solutions.xml",xml_output)
  end

  def export_companies_data
    companies = @current_account.companies.all
    xml_output = companies.to_xml
    write_to_file("Companies.xml", xml_output)
  end

  BATCH_EXPORT_MODULES.each do |entity|
    define_method "export_#{entity}_data" do
      Rails.logger.info "~~~~ In export_#{entity}_data ~~~~"
      batch_size = DataExport::EXPORT_DATA_SPLIT_LIMIT # for all BATCH_EXPORT_MODULES
      entity_count = send("#{entity}_count")
      # return if (entity_count == 0) # users present only under Global WS & tkts only under Non-Global WS-es
      no_of_batches = (entity_count / batch_size).to_i + (find_iteration_batches(entity_count) ? 0 : 1)

      # params definition

      params[:entity_type] = entity.to_s
      params[:file_size] = "DataExport::#{entity.singularize.upcase}_BATCH_SIZE".constantize
      params[:offset] = 0 # initial value of a batch. If count=14K, then offset would be 0, 5K & 10K based on batch_size(5K)
      params[:no_of_batches] = no_of_batches # Total no.of batches. eg: if count=14K, no_of_batches: 3 (B1:(0-5K), B2:(5K-10K), B3:(10K-14K))
      params[:entity_count] = entity_count
      params[:workspace_id] = Workspace.current.try(:display_id)
      params[:data_export_id] = @data_export.id

      if no_of_batches.to_i <= 1 # entity_count <= EXPORT_DATA_SPLIT_LIMIT(5K)
        params[:batch_no] = 1

        if batch_enqueued?(entity, 1)
          Rails.logger.info("#{entity.capitalize} single batch already enqueued for account/ws: #{@current_account.id}/#{Workspace.current.try(:display_id)}")
          return
        end

        send("update_#{entity.to_s.singularize}_batch_status", params[:batch_no], DataExport::EXPORT_BATCH_STATUS[:enqueued])
        update_export_count("#{entity.camelize}#{params[:batch_no]}")
        SidekiqWorker.enqueue(Export::BatchExportData, params)
        return
      end

      # for multiple batches:
      Rails.logger.info "~~~~ In export_#{entity}_data : #{params} ~~~~"
      (0...no_of_batches).each do |offset|
        params[:offset] = offset * batch_size
        params[:batch_no] = offset + 1

        if batch_enqueued?(entity, params[:batch_no])
          Rails.logger.info("#{entity.capitalize} - batch: #{params[:batch_no]} already enqueued for account/ws: #{@current_account.id}/#{Workspace.current.try(:display_id)}")
          next
        end

        update_export_count("#{entity.camelize}#{params[:batch_no]}")
        send("update_#{entity.to_s.singularize}_batch_status", params[:batch_no], DataExport::EXPORT_BATCH_STATUS[:enqueued])
        SidekiqWorker.enqueue(Export::BatchExportData, params)
      end
    end

    define_method "#{entity}_count" do
      Sharding.run_on_replica do
        context = (entity == 'tickets') ? Workspace.current : @current_account # Since, users are not exported WS-wise
        context.send(entity).count
      end
    end
  end

  def export_groups_data
    groups = Workspace.current.groups.all
    xml_output = groups.to_xml(:include => :agent_groups)
    write_to_file("Groups.xml",xml_output)
  end

  def export_problems_data
    i=0
    Workspace.current.problems.includes([:problem_impact, :problem_symptom, :problem_cause, :problem_body, :itil_tasks,
      :problem_articles, :notes, :problem_status, :attachments]).find_in_batches(:batch_size => 300) do |problems|

       xml_output = problems.to_xml(include: {problem_impact: {include: :attachments}, problem_symptom: {include: :attachments}, 
          problem_cause: {include: :attachments}, problem_body: {}, itil_tasks: {}, problem_articles: {}, 
          notes: {include: :attachments} , attachments: {} }) 
      write_to_file("Problems_#{i}.xml",xml_output)
      i+=1
    end
  end

  def export_changes_data
    i=0
    Workspace.current.itil_changes.includes([:change_impact, :change_plan, :change_reason, :change_body, :itil_tasks, :notes,
      :change_status, :attachments]).find_in_batches(:batch_size => 300 ) do |changes|
      xml_output = changes.to_xml(include: {change_impact: {include: :attachments}, change_plan: {include: :attachments}, 
        change_reason: {include: :attachments}, backout_plan: {include: :attachments},  change_body: {}, itil_tasks: {}, 
        notes: {include: :attachments}, attachments: {} })
      write_to_file("Changes_#{i}.xml",xml_output)
      i+=1
    end
  end

  def export_releases_data
    i=0
    Workspace.current.releases.includes([:build_plan, :test_plan, :release_body, :itil_tasks, :notes, :release_status,
      :attachments]).find_in_batches(:batch_size => 300) do |releases|  
      xml_output = releases.to_xml(include: {build_plan: {include: :attachments}, test_plan: {include: :attachments},
        release_body: {}, itil_tasks: {}, notes: {include: :attachments}, attachments: {} } )
      write_to_file("Releases_#{i}.xml",xml_output)
      i+=1
    end
  end

  def export_config_items_data
    i=0
    msp_enabled = @current_account.features_included?(:msp_plugin)
    Workspace.current.config_items.includes([:ci_type, :cmdb_ci_level_0_field,
        :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_ci_level_3_field, :cmdb_ci_level_4_field]).find_in_batches(:batch_size => 300) do |items|
        xml_output = items.to_xml({:msp_enabled => msp_enabled})
        write_to_file("Items_#{i}.xml",xml_output)
        i+=1
    end
  end

  def export_departments_data
    departments = @current_account.departments.all
    msp_enabled = @current_account.features_included?(:msp_plugin)
    root_element = msp_enabled ? "companies" : "departments"
    xml_output = departments.to_xml(:except => [:account_id,:head_id,:prime_user_id],:root => root_element )
    filename = msp_enabled ? "Companies.xml" : "Departments.xml"
    write_to_file(filename,xml_output)
  end
  
  def export_data
    Sharding.run_on_replica do
      if Workspace.current.global_workspace?
        export_modules = %w(solutions departments workspace users)
      else
        export_modules = feature_specific_modules
        export_modules |= %w(groups solutions tickets)
      end

      # In export_modules, placing BATCH_EXPORT_MODULES (tickets & users) at last so that synchronous modules can complete first
      export_modules.each do |mods|
        if export_completed?(mods)
          Rails.logger.info "#{mods.camelize} export already completed for account/ws: #{@current_account.id}/#{Workspace.current.try(:display_id)}"
        else
          safe_send("export_#{mods}_data")
          update_export_count(mods) unless BATCH_EXPORT_MODULES.include?(mods) # no need to mark entity level completion for tickets & users
        end
      end
    end
  end

  def notes_count
    Sharding.run_on_replica do
      @current_account.notes.count
    end
  end

  def batch_size_limit
    DataExport::EXPORT_DATA_SPLIT_LIMIT
  end

  def max_batch_limit
    DataExport::MAX_BATCH_LIMIT
  end

  def find_iteration_batches(count)
    (count % DataExport::EXPORT_DATA_SPLIT_LIMIT) == 0
  end

  def batch_enqueued?(entity_type, batch) # checks context level
    batch_status(entity_type, batch) == DataExport::EXPORT_BATCH_STATUS[:enqueued]
  end

  private

  def feature_specific_modules
    [].tap do |export_modules|
      if @current_account.features_included?(:itil_modules)
        export_modules << :problems
        export_modules << :changes
        export_modules << :releases
      end
      export_modules << :config_items if @current_account.features_included?(:cmdb)
    end
  end

  def export_workspace_data
    xml_output = @current_account.workspaces_from_cache.to_xml
    write_to_file('Workspaces.xml', xml_output)
  end
end
