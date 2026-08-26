# frozen_string_literal: true
class Helpdesk::ExportBatchDataWorker
  include HashUtil
  include SecurityNotification
  include Export::Util

  attr_accessor :offset, :batch, :batch_size, :entity_count, :current_context, :entity_type, :file_size

  def initialize(params)
    Rails.logger.info "~~~~ In Helpdesk::ExportBatchDataWorker : #{params} ~~~~"
    Rails.logger.info "#{params[:entity_type].capitalize} Export Input values #{params} for #{Account.current.id}"
    @batch = params[:batch_no] || params[:batch] # fallback
    @batch_size = params[:no_of_batches] || params[:batch_size] # fallback
    @entity_count = params[:entity_count] || params[:tkts_count] # fallback
    @entity_type = params[:entity_type] || 'tickets'
    @file_size = params[:file_size] || DataExport::TICKET_BATCH_SIZE # fallback
    @email = params[:email]
    @current_context = Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id]]
    @current_context.make_current
    # keeping offset at last since it requires entity_type, batch & current_context
    @offset = (get_batch_offset || params[:offset]).to_i
  end

  def export_data
    Sharding.run_on_replica do
      begin
        @current_account ||= Account.current
        i = get_iterator

        context = (entity_type == 'tickets') ? current_context : @current_account # Since, users are not exported WS-wise

        if batch_completed?
          # Current workspace ID taken from export_<user/ticket>_status_hash
          Rails.logger.info("#{entity_type.capitalize} - batch: #{@batch} already completed for account/ws: #{@current_account.id}/#{@current_context.try(:display_id)}")
        else
          # @batch not yet completed/started
          send("update_#{@entity_type.to_s.singularize}_batch_status", @batch, DataExport::EXPORT_BATCH_STATUS[:started])
          modules_included, xml_condition = get_modules_and_xml_condition

          while batch_loop_can_run?
            limit = get_limit_value
            records = context.send(entity_type).includes(modules_included).offset(offset).limit(limit).to_a

            if entity_type.eql?('tickets') && @current_account.agent_skills_configured?
              skill_ids = records.filter_map(&:skill_id).uniq
              if skill_ids.any?
                skills = ::SkillCore::Services::PublicInterface.load_skills(skill_ids)
                preloaded_skills = skills.index_by { |skill| skill[:id] }
                xml_condition = xml_condition.merge(preloaded_skills: preloaded_skills)
              end
            end
            xml_output = records.to_xml(xml_condition)
            write_to_file("#{entity_type.capitalize}#{@batch}_#{i}.xml", xml_output)
            i += 1
            @offset += @file_size
            set_batch_offset(@offset)
          end

          Rails.logger.info "Successfully written the #{entity_type.capitalize} files in Batch: #{@batch} for account/ws: #{@current_account.id}/#{@current_context.try(:display_id)}"

          send("update_#{@entity_type.to_s.singularize}_batch_status", @batch, DataExport::EXPORT_BATCH_STATUS[:completed])
        end

        if completed_ws_batches?
          Rails.logger.info "In #{@entity_type}. Completing process for #{@current_account.id}, ws_id: #{current_context.try(:display_id)}, Batch-size : #{@batch_size}, Batch : #{@batch}"
          SidekiqWorker.enqueue(Export::CompleteExportWorker, {entity_type: @entity_type, email: @email, workspace_id: current_context.try(:display_id)})
        end
      rescue => e
        load_data_export
        Sharding.run_on_primary do
          @data_export.terminated!(e.message + "\n" + e.backtrace.join("\n"))
        end
        remove_hash_values
        empty_batch_processing_queue
        Rails.logger.info "#{@current_account.id} Export process has been failed with error: #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  private

  def get_iterator
    processed = @offset % DataExport::EXPORT_DATA_SPLIT_LIMIT # already processed files count in current batch before restart if any
    processed / @file_size
  end

  def batch_completed? # checks context level
    batch_status(@entity_type, @batch) == DataExport::EXPORT_BATCH_STATUS[:completed]
  end

  def batch_key
    @batch_key ||= "#{Workspace.current.id}_#{@batch}" # 100012389_4
  end

  def get_batch_offset
    BaseRedis::SpamWatcher.get_value_from_hash_key(batch_offset_hash(entity_type), batch_key) # last offset_val stored in set_batch_offset
  end

  def set_batch_offset(offset_val)
    BaseRedis::SpamWatcher.add_to_hash(batch_offset_hash(entity_type), batch_key, offset_val) # Workspace included in batch_key
  end

  def get_modules_and_xml_condition
    if entity_type.eql?('tickets')
      modules_included = [:attachments] # notes not included as part of export optimisation
      xml_condition = {recent_notes: TicketConstants::RECENT_NOTES_COUNT} # getting latest notes to prevent Restart issue
    else
      modules_included = [:departments]
      xml_condition = {
        except: [:crypted_password, :password_salt, :persistence_token, :single_access_token, :perishable_token],
        msp_enabled: @current_account.features_included?(:msp_plugin)
      }
    end
    return modules_included, xml_condition
  end

  def get_limit_value
    return DataExport::USER_BATCH_SIZE if entity_type == 'users' # for users, no validation since the file_size is 1000
    [(@batch * DataExport::EXPORT_DATA_SPLIT_LIMIT - @offset), @file_size].min # for tickets, if offset is 4800(16*300), diff = 200 --- 16 files with 300 tkts & 17th file with 200 tkts
  end

  # def export_check_status
  #   # queue_size = check_queue_size(@current_account.id)
  #   # is_batch_running = find_batch_runnning_status
  #   !is_any_batch_running
  # end

  # the below will give status of each batch execution the key value will be like {"Tickets1_0"=>"3"}
  def all_batch_complete?
    users_hash = BaseRedis::SpamWatcher.get_full_hash(account_users_key)
    tickets_hash = BaseRedis::SpamWatcher.get_full_hash(account_tickets_key)
    Rails.logger.info "~~~ #{users_hash.inspect} || #{tickets_hash.inspect}"
    completed = (users_hash.merge!(tickets_hash)).detect { |_, val| val.to_i != DataExport::EXPORT_BATCH_STATUS[:completed] }.nil?
    # BaseRedis::SpamWatcher.add_to_hash(ws_export_status, Workspace.current.try(:display_id), DataExport::EXPORT_BATCH_STATUS[:completed]) if completed
    completed
  end

  def batch_loop_can_run?
    # Rails.logger.info "Validation Result : #{multiple_batches_validation?}"
    single_batch_validation? || multiple_batches_validation?
  end

  def single_batch_validation?
    (single_batch? && offset_tkt_val?)
  end

  def multiple_batches_validation?
    # Rails.logger.info "multiple_batches_validation? : #{@offset}, Batch : #{@batch}, offset_tkt_val : #{offset_tkt_val?} "
    ((multiple_batches? && offset_tkt_val?) && (@offset < (@batch * DataExport::EXPORT_DATA_SPLIT_LIMIT)))
  end

  def single_batch?
    @batch_size == 1
  end

  def multiple_batches?
    @batch_size > 1
  end

  def completed_all_batches? # both for single & multiple batch export
    # Rails.logger.info "completed_multiple_batches : #{@batch_size},export_check_status: #{all_batch_complete?} "
    all_batch_complete? && no_error_in_any_batch?
  end

  def offset_tkt_val?
    @offset < @entity_count
  end

  def no_error_in_any_batch?
    no_error = true
    @current_account ||= Account.current
    data_export = @current_account.data_exports.data_backup.first
    no_error = false if data_export&.last_error
    no_error
  end

  def all_ws_batch_complete?
    Account.current.workspaces_from_cache.each do |workspace|
      key_name = workspace.global_workspace? ? :export_batch_user_status : :export_batch_status
      batch_status_key = Redis::RedisKeys.multi_key(key_name, Account.current.id, workspace.display_id) # set via account_tickets_key/account_users_key
      batch_statuses = BaseRedis::SpamWatcher.get_full_hash(batch_status_key).to_h # converts nil to {}
      # batch_statuses.blank? -> Workspace not processed yet
      return false if batch_statuses.blank? || (batch_statuses.detect { |_k, status| status.to_i != DataExport::EXPORT_BATCH_STATUS[:completed] }.present?)
      true
    end
  end

  def completed_ws_batches?
    all_batch_complete? && all_ws_batch_complete? && no_error_in_any_batch?
  end
end
