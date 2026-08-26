# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Workspace::DataMigration < Struct.new(:migration_params)
  include Export::Util
  include DataMigrationConstants
  include DataMigrationHelper

  attr_reader :source_workspace, :target_workspace, :group_mappings, :data_mig_record,
              :success_count, :failed_count, :total_count, :module_name, :validate_response

  def migrate
    start_time = Time.now.utc
    Rails.logger.info("Start time: #{start_time}")
    begin
      initialize_params
      Workspace::Migration::DataMigrationService.set_ws_migration_thread unless Account.current.restrict_open_mig?
      part1_start_time = Time.now.utc
      Rails.logger.info("Part 1 Start time: #{part1_start_time}")
      migration_data = [generate_csv(csv_headers, :move_data), module_name.pluralize]
      part1_time_taken = Time.now.utc - part1_start_time
      Rails.logger.info("Part 1 time_taken: #{part1_time_taken}")

      part2_start_time = Time.now.utc
      Rails.logger.info("Part 2 Start time: #{part2_start_time}")
      csv_strings = additional_csv_strings << migration_data
      csv_strings.each do | csv, file_name_prefix|
        attach_csv_file(csv, file_name_prefix)
      end
      part2_time_taken = Time.now.utc - part2_start_time
      Rails.logger.info("Part2 time_taken: #{part2_time_taken}")
      handle_success
    rescue => e
      error_code = 'WS::Mig::GENERIC_ERROR'
      error_message = "[WS::Mig] class=Workspace::DataMigration::#{e.class}, account_id=#{Account.current.id}, message=Data migration failed for acc: #{Account.current.id}, exception=#{e.to_s}, backtrace=#{e.backtrace.first}"
      Rails.logger.error "[WS::Mig] error_code=#{error_code}, error_message=#{error_message},exception = #{e.inspect}, #{e.backtrace.join("\n\t")}"
      process_migration_failure(error_code, error_message)
    ensure
      Workspace::Migration::DataMigrationService.clear_ws_migration_thread
    end
    total_time = Time.now.utc - start_time
    Rails.logger.info("Total migration time: #{total_time}")
  end

  def total_records
    scoper.where(query_conditions).joins(joins).size
  end

  private

  def initialize_params
    load_workspaces
    load_group_mappings
    load_data_migration_record
    @success_count = @failed_count = 0
    @total_count = migration_params[:count]
    @module_name = migration_params[:module]
    @validate_response = migration_params[:validate_response]
  end

  def move_data(csv)
    start_time = Time.zone.now
    set_to_cache
    scoper.where(query_conditions).joins(joins).find_in_batches(batch_size: 200) do |entities|
      if DataMigrationStatus.fetch&.stopped
        Rails.logger.info "[WS_Mig]:: Data movement stopped for acc: #{Account.current.id}, t: #{total_count} m: #{success_count}, f: #{failed_count}"
        return
      end
      entities.each do |entity|
        begin
          attributes, errors = prepare_for_move(entity)
          if errors.present?
            csv << skip_entity(entity, errors)
            next
          end
          load_from_cache(entity)
          callbacks = !Account.current.restrict_open_mig?
          move_start_time = Time.now.utc
          csv << move_entity(entity, attributes, callbacks)
          Rails.logger.info "Ticket move time: #{move_start_time - Time.now.utc}"
          @success_count += 1
        rescue => ex
          csv << skip_entity(entity, [I18n.t("tools_migration.#{module_name}.internal_error")], ex)
        end
      end
      DataMigrationStatus.fetch&.update_progress(success_count, failed_count)
      Rails.logger.info "[WS_Mig]:: Data movement in progress for acc: #{Account.current.id}, t: #{total_count} m: #{success_count}, f: #{failed_count}"
    end
    time_taken = (Time.zone.now - start_time)
    Rails.logger.info "[WS_Mig]:: Data movement completed for acc: #{Account.current.id}, t: #{total_count} m: #{success_count}, f: #{failed_count}, time: #{time_taken}"
  end

  def skip_entity(entity, errors, excp = nil)
    @failed_count += 1
    entity.reload # to ignore cached values during migration process
    Rails.logger.error "[WS_Mig]:: Data movement skipped for acc: #{Account.current.id}, tkt: #{entity.id}, #{errors.inspect}, #{excp&.inspect}, bt: #{excp&.backtrace}"
    [entity.human_display_id, I18n.t('tools_migration.status.failed'), errors.join(',')]
  end

  def generate_csv(headers, data)
    CSV.generate do |csv|
      csv << headers
      send(data, csv)
    end
  end

  def scoper
    raise StandardError.new("scoper is not implemented in #{self.class.name}")
  end

  def query_conditions
    []
  end

  def joins
    []
  end

  def additional_csv_strings
    []
  end

  def load_workspaces
    @source_workspace = get_workspace(migration_params[:source_workspace_id])
    @target_workspace = get_workspace(migration_params[:target_workspace_id])
  end

  def get_workspace(workspace_id)
    Account.current.workspaces.visible.find_by(display_id: workspace_id)
  end

  def find_matching_group(item, errors)
    target_group_id = group_mappings.find { |m| m['source_group_id'] == item.group_id }&.dig('target_group_id')
    if target_group_id.blank?
      errors << I18n.t('tools_migration.agent_group_not_exist.mapping_table', group_name: item.group.name)
      return
    end
    target_group = target_workspace.groups_from_cache.detect { |grp| target_group_id == grp.id }

    if target_group.blank?
      errors << I18n.t('tools_migration.agent_group_not_exist.workspace', group_name: item.group.name, workspace: target_workspace.name)
      return
    end
    target_group
  end

  def agent_group_member?(user_id, group_id)
    group_id.blank? || target_workspace.agent_groups.where(user_id: user_id, group_id: group_id, observer: false).exists?
  end

  def load_group_mappings
    @group_mappings = {}
    condition = {source_workspace_id: source_workspace.display_id, target_workspace_id: target_workspace.display_id}
    mapping = Account.current.data_migration_mappings.where(condition).first&.backup
    @group_mappings = mapping.group_mappings if mapping.present?
  end

  def load_data_migration_record
    @data_mig_record = Account.current.data_migrations.find(migration_params[:data_migration_id])
  end

  def handle_success
    data_mig_record.update({moved_count: success_count, status: DataMigrationConstants::MIGRATION_STATUS[:completed]})
    DataMigrationStatus.fetch&.purge
    DataMigrationMailer.data_migration_success({target_workspace: target_workspace,
                                                total_count: total_count,
                                                module: module_name,
                                                data_migration: data_mig_record,
                                                success_count: success_count}).deliver_custom
    Rails.logger.info "[WS_Mig]:: Data migration completed for acc: #{Account.current.id}"
  end

  def attach_csv_file(file_string, file_name_prefix)
    start_time = Time.zone.now
    file = create_file('csv', file_string, file_name_prefix)
    build_attachment(file, file_name_prefix)
    FileUtils.rm_f(file)
    time_taken = (Time.zone.now - start_time)
    Rails.logger.info "[WS_Mig]:: Data migration csv attachment done for acc: #{Account.current.id}, time: #{time_taken}"
  end

  def build_attachment(file_path, description)
    file = File.open(file_path, 'r')
    attachment = data_mig_record.attachments.create({description: description, content: file, account_id: Account.current.id})
    attachment.skip_file_type_validation = true
    attachment.save!
  end

  def process_migration_failure(error_code = "WS::Mig::StandardError", error_message = "Error in workspace data migration: An unexpected issue occurred" )
    Rails.logger.error("[WS_Mig] WS_HAYSTACK_ALERT=migration_failure, error_code: #{error_code}, data_migration_record_id: #{@data_mig_record.id}, message: #{error_message}")
    error_details = { code: error_code.to_s, message: error_message.to_s }.compact
    data_mig_record.update({moved_count: success_count, status: DataMigrationConstants::MIGRATION_STATUS[:failed], error_details: error_details.to_json})
    DataMigrationStatus.fetch&.error
  end

  def load_from_cache(entity)
  end

  def set_to_cache
  end
end
