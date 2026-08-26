# frozen_string_literal: true
class Sandbox::MarkFormservFieldChanges
  include Sandbox::SandboxMapperUtil
  def initialize(module_name, formserv_object, fields_before_update, fields_after_update, deleted_field_ids = nil)
    @formserv_object = formserv_object
    @workspace_id = @formserv_object.safe_send(:fetch_ws_id) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    return unless Account.current.v2_prod?

    @prod_account_id = Account.current.safe_send(:prod_account_id)
    @module_name = (Account.current.sandbox_v3?) ? module_name.camelize : module_name

    @fields_before_update = fields_before_update
    @ids_before = @fields_before_update.map { |field| field['id'] }

    @fields_after_update = fields_after_update
    @ids_after = @fields_after_update.map { |field| field['id'] }

    @deleted_field_ids = deleted_field_ids
    @deleted_field_ids ||= @ids_before - @ids_after
  end

  def perform
    return if @prod_account_id.blank?
    mark_added_fields
    mark_deleted_fields
    mark_modified_fields
  rescue => exception
    Rails.logger.info("Sandbox::MarkFormservFieldChanges class=#{@formserv_object.class} id=#{@formserv_object.try(:id)} exception=#{exception.message} backtrace=#{exception.backtrace}")
    newrelic_begin_rescue { raise exception }
  end

  def mark_added_fields
    (@ids_after - @ids_before).each do |field_id|
      execute_on_sandbox_mapper(:create, mappers_args({ workspace_id: @workspace_id, module_name: @module_name,
        sb_record_id: field_id, mapper_key: :added, account_id: @prod_account_id, sandbox_account_id: Account.current.id }))
    end
  end

  def mark_deleted_fields
    @deleted_field_ids.each do |field_id|
      mapper = execute_on_sandbox_mapper(:find, mappers_args({ workspace_id: @workspace_id, module_name: @module_name,
        sb_record_id: field_id, account_id: @prod_account_id, sandbox_account_id: Account.current.id }))

      if mapper.present?
        if mapper.mapper_key == 'added'
          mapper.destroy
        else
          mapper.update(mapper_key: :deleted)
        end
      else
        execute_on_sandbox_mapper(:create, mappers_args({ workspace_id: @workspace_id, module_name: @module_name,
          sb_record_id: field_id, mapper_key: :deleted, account_id: @prod_account_id, sandbox_account_id: Account.current.id }))
      end
    end
  end

  def mark_modified_fields
    (@ids_before & @ids_after).each do |field_id|
      before = @fields_before_update.detect { |field| field['id'] == field_id }
      after = @fields_after_update.detect { |field| field['id'] == field_id }
      diff = Hashdiff.diff(before, after)

      is_already_marked = execute_on_sandbox_mapper(:find_list, mappers_args({ workspace_id: @workspace_id, module_name: @module_name,
        sb_record_id: field_id, account_id: @prod_account_id })).exists?
      execute_on_sandbox_mapper(:create, mappers_args({ workspace_id: @workspace_id, module_name: @module_name,
        sb_record_id: field_id, mapper_key: :modified, account_id: @prod_account_id })) if diff.present? && !is_already_marked
    end
  end

  def mappers_args(args)
    return args if Account.current.sandbox_v3?
    args[:sb_job_id] = sandbox_create_job.id
    args
  end

  def sandbox_create_job
    @_sandbox_create_job ||= SandboxJob.find_by(account_id: @prod_account_id, job_type: SandboxJob::JOB_TYPES[:account_creation],
      status: SandboxJob::STATUSES[:completed], workspace_id: @workspace_id)
  end
end
