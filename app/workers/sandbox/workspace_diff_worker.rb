module Sandbox
  class WorkspaceDiffWorker < BaseWorker
    include Sandbox::HelperMethods
    include Sandbox::Handler::DiffDecorator
    include Sandbox::Constants
    include Sandbox::SandboxMapperUtil

    sidekiq_options queue: :legacy_sandbox

    def perform(args)
      begin
        Rails.logger.info "WorkspaceDiffWorker :: args :: #{args.inspect}"
        Thread.current[:v2_diff] = true
        @job_type = SandboxJob::JOB_TYPES[:diff_calculation]
        ActsAsTenant.current_tenant = Account.current
        init_context(args)
        @git_client = Sandbox::WorkspaceGitClient.new(diff_dir_path)
        init_sb_jobs
        Thread.current[:sandbox_data_migration] = true
        production_branch = get_diff_branch(PRODUCTION_BRANCH)
        sandbox_branch = get_diff_branch(SANDBOX_BRANCH)
        prepare_branch(@pd_acc_id, production_branch, SandboxJob::JOB_TYPES[:data_to_file_prod], @pd_dump_job)
        @git_client.clear_tracked_files
        prepare_branch(@sb_acc_id, sandbox_branch, SandboxJob::JOB_TYPES[:data_to_file_sandbox], @sb_dump_job)
        git_diff = @git_client.get_differences(production_branch, sandbox_branch)

        system_diff = get_diff_hash(git_diff, @git_client)
        store_in_cloud(cloud_path_by_diff(Sandbox::Constants::SYSTEM_DIFF), system_diff)

        ui_diff = decorate_diff_content(system_diff.deep_symbolize_keys!)
        store_in_cloud(cloud_path_by_diff(Sandbox::Constants::UI_DIFF), ui_diff)

        @merge_job.mark_as_completed!
        @diff_job.update_progress(DIFF_STATE[:merge_branch])
        @diff_job.mark_as_completed!
      rescue => exp
        send_email_notification(exp)
        create_support_ticket(exp)
        mark_jobs_as_error(exp)

        msg = "workspace_diff_worker: exception pd_acc_id=#{@pd_acc_id} sb_acc_id=#{@sb_acc_id} message=#{format_exception(exp)}"
        Rails.logger.error(msg)
        NewRelic::Agent.notice_error(exp, {description: msg})
      ensure
        remove_directory(diff_dir_path)
        Thread.current[:sandbox_data_migration] = nil
        ActsAsTenant.current_tenant = nil
        Thread.current[:v2_diff] = nil
        clear_import_mapper if Workspace.multi_workspace_mode?
      end
    end

    def init_context(args)
      @args = args
      @sb_acc_id = Account.current.id
      @pd_acc_id = Account.current.prod_account_id
      @ws_id = nil
      @ws = nil
      init_workspace_context(args)
    end

    def init_workspace_context(args)
      @ws_id = args[:workspace_display_id]
      @ws = Workspace.find_by(display_id: args[:workspace_display_id]).try(:make_current)
      raise "workspace_diff_worker: workspace_not_found" unless @ws_id.present? && @ws.present?
    end

    def init_sb_jobs
      @diff_job = search_sandbox_job(@pd_acc_id, @sb_acc_id, SandboxJob::JOB_TYPES[:diff_calculation], SandboxJob::STATUSES[:in_progress], @ws_id).last
      @pd_dump_job = search_sandbox_job(@pd_acc_id, @sb_acc_id, SandboxJob::JOB_TYPES[:data_to_file_prod], [SandboxJob::STATUSES[:in_progress], SandboxJob::STATUSES[:completed]], @ws_id).last
      @sb_dump_job = search_sandbox_job(@pd_acc_id, @sb_acc_id, SandboxJob::JOB_TYPES[:data_to_file_sandbox], [SandboxJob::STATUSES[:in_progress], SandboxJob::STATUSES[:completed]], @ws_id).last
      @merge_job = search_sandbox_job(@pd_acc_id, @sb_acc_id, SandboxJob::JOB_TYPES[:merge_branch], SandboxJob::STATUSES[:in_progress], @ws_id).last
      @merge_job ||= create_sandbox_job(@pd_acc_id, @sb_acc_id, SandboxJob::JOB_TYPES[:merge_branch], @ws_id)
      sb_data_module_ids
    end

    def prepare_branch(account_id, branch, sb_job_type, dump_job)
      raise 'workspace_diff_worker: Job not found' if dump_job.blank?
      @git_client.create_branch(branch)
      perform_in_shard(account_id) do
        populate_import_mapper(true) if Account.current.is_prod? && Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
        dump_data_to_file(account_id)
        clear_import_mapper if Account.current.is_prod? && Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
      end
      @git_client.commit_files(branch, diff: true)
      dump_job.mark_as_completed!
      @diff_job.update_progress(DIFF_STATE[:data_to_file])
    end

    def dump_data_to_file(account_id, sb_acc_available = false)
      @_sb_data_module_ids ||= {}
      @field_transform_mapper ||= {}
      @field_ff_transform_mapper ||= {}
      @copyable_lists_from_nodes = nil
      Sharding.select_shard_of(account_id) do
        @_sb_data_module_ids.each do |model_class, _ids|
          model_class = model_class.camelize unless Account.current.sandbox_v3?
          next unless TABLE_ORDER.key?(model_class)
          dependencies = TABLE_ORDER[model_class]
          copyable_ids = send("copyable_#{model_class.demodulize.downcase}_list") if TRUNCATABLE_MODEL_LIST.include?(model_class) && !IGNORE_TRUNCATE_DIFF.include?(model_class)
          copyable_ids = send(:copyable_documenttemplate_list, sb_acc_available) if model_class.eql?('DocumentTemplate')
          create_files_for_batch(model_class, dependencies, copyable_ids, sb_acc_available)
        end
      end
    end

    def perform_in_shard(account_id)
      acc = Account.current
      begin
      Sharding.select_shard_of(account_id) do
        Account.fetch_by_id(account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        yield
      end
      rescue => e
        raise e
      ensure
        acc.make_current
        ActsAsTenant.current_tenant = Account.current
      end
    end

    def sb_data_module_ids
      @_sb_data_module_ids ||= begin
        query = Account.current.sandbox_v3? ? sb_data_query_v3 : sb_data_query_v2
        by_mod_name = execute_on_sandbox_mapper(:find_list, query).group_by(&:module_name)
        (by_mod_name || {}).transform_values! { |recs| recs.map(&:sb_record_id).map(&:to_i) }
      end
    end

    def sb_data_query_v2
      create_job = SandboxJob.where({
        account_id: @pd_acc_id,
        sandbox_account_id: @sb_acc_id,
        job_type: SandboxJob::JOB_TYPES[:account_creation],
        workspace_id: @ws_id
      }).last
      { sb_job_id: create_job.id, account_id: @pd_acc_id, mapper_key: MAPPER_OPERATION }
    end

    def sb_data_query_v3
      { account_id: @pd_acc_id, sandbox_account_id: @sb_acc_id, mapper_key: MAPPER_OPERATION, workspace_id: @ws_id }
    end

    def get_dump_path
      diff_dir_path
    end

    def filter_model_class_v2_diff(klass, copyable_ids, is_create)
      Rails.logger.info "WorkspaceDiffWorker :: filter_model_class_v2_diff :: #{klass.name}"
      copyable_ids = transform_filter_ids(klass.name, copyable_ids) if copyable_ids
      return filter_without_sb_data(klass, copyable_ids) if IGNORE_SB_MAPPER_FILTER.include?(klass.name)
      filter_with_sb_data(klass, nil, copyable_ids)
    end

    def filter_without_sb_data(klass, copyable_ids)
      workspace_id = Workspace.current.display_id unless klass == Workspace || !klass.column_names.include?('workspace_id')
      copyable_ids = Workspace.current.id if klass == Workspace
      query = {account_id: Account.current.id}
      query[:workspace_id] = workspace_id if workspace_id.present?
      query[:id] = copyable_ids if copyable_ids
      klass.where(query)
    end

    def fetch_child_objects(object, association)
      ch_obs = object.safe_send(association.is_a?(Array) ? association.first : association)
      klass = get_klass_name(ch_obs)
      return if klass == NilClass || ch_obs.blank?
      return ch_obs if IGNORE_SB_MAPPER_FILTER_CHILD_MOD.include?(klass.name)
      filter_with_sb_data(klass, ch_obs)
    end

    def get_klass_name(object)
      begin
        object.model
      rescue
        object.is_a?(Class) ? object : object.class
      end
    end

    def filter_with_sb_data(klass, scoper = nil, copyable_ids = nil)
      klass_name = Account.current.sandbox_v3? ? klass.name : klass.name.underscore
      return klass.none unless sb_data_module_ids.key?(klass_name)
      scope = scoper.presence || klass
      filter_klass(scope, klass_name, copyable_ids)
    end

    def filter_klass(scope, klass_name, copyable_ids)
      begin
        filter_ids = sb_data_module_ids[klass_name]
        filter_ids = transform_filter_ids(klass_name, filter_ids)
        filter_ids = filter_ids & copyable_ids if copyable_ids
        filtered_klass = scope.where(id: filter_ids)
        Rails.logger.info "WorkspaceDiffWorker :: filter_klass :: scope :: #{scope.inspect} :: klass_name :: #{klass_name.inspect} :: sb_data_module_ids[klass_name] :: #{sb_data_module_ids[klass_name].inspect} :: filtered_klass :: #{filtered_klass.inspect}"
        filtered_klass
      rescue
        return unless sb_data_module_ids[klass_name].is_a?(Array)
        Array(scope) if filter_ids.present? && filter_ids.include?(scope.id)
      end
    end

    def transform_filter_ids(klass_name, filter_ids)
      return filter_ids unless Account.current.is_prod? && Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
      return if @import_mapper_info.blank?
      mapper = @import_mapper_info[klass_name.camelize.to_sym]
      return filter_ids if mapper.blank?
      sb_values = mapper.values
      transformed_ids = []
      filter_ids.each do |id|
        sb_values.include?(id) ? transformed_ids << mapper.key(id) : transformed_ids << id
      end
      transformed_ids
    end

    def send_email_notification(exp)
      send_error_notification(format_exception(exp), I18n.t('sandbox.diff_sandbox'), @pd_acc_id, @sb_acc_id)
    end

    def create_support_ticket(exp)
      current_user = Account.current.users.find(@args[:current_user_id]) if @args[:current_user_id]
      raise_ticket(SB_DIFF_ERROR_EMAIL, I18n.t('sandbox.diff_failure'), Account.current, current_user.email) if current_user
    end

    def mark_jobs_as_error(exp)
      @pd_dump_job.mark_as_error!(format_exception(exp)) if @pd_dump_job
      @sb_dump_job.mark_as_error!(format_exception(exp)) if @sb_dump_job
      @merge_job.mark_as_error!(format_exception(exp)) if @merge_job
      @diff_job.mark_as_error!(format_exception(exp)) if @diff_job
    end

    def format_exception(exp)
      @_format_exception ||= "#{exp}\nMessage - #{exp.message}\nBacktrace -\n#{exp.backtrace.join('\n')}"
    end

    def store_in_cloud(path, data)
      CloudAdapter::Storage.store(path, data.to_yaml, S3_CONFIG[:bucket])
    end

    def diff_dir_path
      @_diff_dir_path ||= "#{get_sb_root_folder}/#{pd_sb_ws}"
    end

    def cloud_path_by_diff(type)
      "#{SandboxConfig[Rails.env]['dump_folder']}/#{@pd_acc_id}/#{type}_#{pd_sb_ws}.yml"
    end

    def pd_sb_ws
      @_pd_sb_ws ||= "#{@pd_acc_id}_#{@sb_acc_id}_#{@ws_id}"
    end

    def transform_git_op(operation)
      (operation === OPERATION_MODIFIED) ? OPERATION_CONFLICT : operation
    end

    def formserv_diff_details(ancestor_hash, prod_hash, sandbox_hash)
      {prod_data: prod_hash, sandbox_data: sandbox_hash,
        ancestor_data: Sandbox::GenerateAncestorFieldData.new(prod_hash, sandbox_hash).perform }
    end

    def get_diff_branch(branch_name)
      "#{branch_name}_#{@pd_acc_id}_#{@sb_acc_id}_#{@ws_id}"
    end
  end
end
