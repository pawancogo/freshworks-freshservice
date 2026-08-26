  # frozen_string_literal: true
  module Sandbox
  module HelperMethods

    require 'hashdiff'
    include Sandbox::Utils
    include Sandbox::Helper::FileHelper
    include Sandbox::Helper::DataHelper
    include Sandbox::PostMigrationHelper
    include Sandbox::Helper::EmailHelper
    include Sandbox::Helper::TicketFieldsHelper

    DIFF_QUEUED = 'diff_queued'.freeze
    DIFF_ERROR = 'diff_error'.freeze

    def build_parent_hash
      {}.tap do |p_hash|
        TABLE_ORDER.each do |parent, child|
          child.each do |c_name, c_dependency|
            p_hash[c_name] = parent
            c_dependency.last.keys.each { |dep_model| p_hash[dep_model] = c_name } if c_dependency.is_a?(Array)
          end if child
        end
      end
    end

    def get_diff_hash (diff,git_client)
      diff_hash = {}
      mod_delete_map = {}
      diff.each do |k,v|
        v.each do |file_name,commit_hash|
          diff_details = {}
          next if file_name.blank? || file_name.include?("README".freeze)
          file_info = file_name.split("/")
          mod_name = file_info[0..-2].join("/")
          next if SYNC_IGNORE_LIST.include?(mod_name.camelize) && !Thread.current[:account_clone]
          next unless mod_name.present?
          class_name = mod_name.camelize
          operation = k
          # skip object_records if the parent business_object is deleted
          next if mod_name.eql?(OBJECT_RECORDS_MODEL) && diff_hash.dig(BUSINESS_OBJECT_MODEL, :deleted, "#{file_info.last.split('_').first}.txt")
          case k
            when OPERATION_ADDED
              diff_details = YAML.load(git_client.get_commit_content(commit_hash[1])).deep_symbolize_keys!
              stringify_doc_field_placeholders(diff_details) if class_name.eql?(CATALOG_ITEM_MODEL)
          when OPERATION_MODIFIED, OPERATION_CONFLICT
              if operation.eql?(OPERATION_CONFLICT) && (commit_hash[0].eql?(ANCESTOR_COMMIT_DEFAULT) || commit_hash[1].eql?(ANCESTOR_COMMIT_DEFAULT))
                (mod_delete_map[mod_name] ||= []) << get_id_from_file(file_info.last.to_s) if DELETABLE_DEPENDENCIES_LIST.key?(mod_name)
                diff_details = nil
              else
                #Temp looger for analysing module which is casuing Deep symbolize error
                test_module = YAML.load(git_client.get_commit_content(commit_hash[1]))
                Rails.logger.info "Deep symbolize error log : #{test_module}"
                if test_module.nil?
                  Rails.logger.info "Deep symbolize error module ::  #{mod_name} , file_name #{file_name}, operation #{k}, commit_hash #{commit_hash.inspect}"
                end
                sandbox_hash = YAML.load(git_client.get_commit_content(commit_hash[1])).deep_symbolize_keys!
                stringify_doc_field_placeholders(sandbox_hash) if class_name.eql?(CATALOG_ITEM_MODEL)
                prod_hash = YAML.load(git_client.get_commit_content(commit_hash[0])).deep_symbolize_keys!
                ancestor_commit = operation.eql?(OPERATION_CONFLICT) ? commit_hash[2] : git_client.get_root_commit_id(file_name)
                ancestor_hash = YAML.load(git_client.get_commit_content(ancestor_commit)).deep_symbolize_keys!
                if mod_name.camelize.eql?(ITIL_PRODUCT_VENDOR_MODEL)
                  # YAML - ruby 2.4 will dump and load any BigDecimal value as 0.0 and YAML - ruby 2.6 is not able to dump or load BigDecimal value
                  # ancestor_commit containing the dumped BigDecimal value causes error while loading with ruby 2.6
                  # this temporary fix for backward compatibility can be removed after six months (i.e on August 2022)
                  commit_content = git_client.get_commit_content(ancestor_commit).gsub('!ruby/object:BigDecimal {}', prod_hash[:price])
                  ancestor_hash = YAML.load(commit_content).deep_symbolize_keys!
                end
                if FORMSERV_MODELS.include?(class_name)
                  diff_details = formserv_diff_details(ancestor_hash, prod_hash, sandbox_hash)
                elsif LEGO_MODELS.include?(class_name)
                  if operation.eql?(OPERATION_MODIFIED) && class_name.eql?(OBJECT_RECORDS_MODEL) && ignorable_records?(ancestor_hash, prod_hash, sandbox_hash)
                    diff_details = nil
                  elsif operation.eql?(OPERATION_MODIFIED) && class_name.eql?(BUSINESS_OBJECT_MODEL)
                    # if operation is modified, sandbox_hash will also have prod changes made after sb creation. so setting prod_hash as ancestor_data
                    diff_details = { ancestor_data: prod_hash.deep_dup, sandbox_data: sandbox_hash, prod_data: prod_hash }
                  else
                    diff_details = { ancestor_data: ancestor_hash, sandbox_data: sandbox_hash, prod_data: prod_hash }
                  end
                else
                  hash_diff(prod_hash, sandbox_hash, diff_details)
                  reject_nil_to_empty_changes(diff_details)
                end
                if operation.eql?(OPERATION_CONFLICT)
                  if SOFT_DELETE_MODULES.include?(class_name) && deleted_in_prod?(prod_hash, sandbox_hash)
                    diff_details = sandbox_hash
                    operation = OPERATION_ADDED
                  else
                    # ignoring this from system diff as well to maintain consistency between system diff and ui diff
                    handle_diff_ignorable_column(mod_name, diff_details)
                    check_field_option_change(diff_details) if mod_name.camelize.eql?(ITIL_FIELD_MODEL)
                    operation, diff_details = perform_conflict_operation(mod_name, diff_details, prod_hash, sandbox_hash, ancestor_hash, operation)
                  end
                else
                  operation = perform_sync_error(mod_name, prod_hash, sandbox_hash, ancestor_hash, operation)
                end
              end
              if mod_name.eql?(CONTACT_FIELD_MODEL.underscore) && (diff_details.keys & [:position]).present? && operation.eql?(OPERATION_MODIFIED)
                diff_details.delete(:position)
              end
            when :deleted
              deleted_content = git_client.get_commit_content(commit_hash[0])
              diff_details = YAML.load(deleted_content).deep_symbolize_keys!
              if NON_DELETE_MODULES.include?(mod_name)
                column = mod_name.eql?("agent") ? :user_id : :id
                (mod_delete_map[mod_name] ||= []) << diff_details[column]
                diff_details = nil
              end
          end
          if diff_details.present?
            op = transform_git_op(operation)
            file_id = file_info.last
            diff_hash[mod_name] ||= {}
            diff_hash[mod_name][op] ||= {}
            diff_hash[mod_name][op][file_id] = diff_details
          end
        end
      end
      clean_up_non_deleted_nest(mod_delete_map, diff_hash)
      clean_up_unwanted_changes(diff_hash) unless Thread.current[:account_clone]
      handle_sync_error_for_parent(diff_hash)
      diff_hash
    end

    def transform_git_op(operation)
      operation
    end

    def formserv_diff_details(ancestor_hash, prod_hash, sandbox_hash)
      {ancestor_data: ancestor_hash, prod_data: prod_hash, sandbox_data: sandbox_hash}
    end

    def deleted_in_prod?(prod_hash, sandbox_hash)
      # the condition is used to handle conflict when business calendar is deleted in production but not in sandbox
      prod_hash[:deleted] && !sandbox_hash[:deleted] && Thread.current[:sandbox_data_migration]
    end

    def clean_up_non_deleted_nest(non_delete_mod_map, diff)
      non_delete_mod_map.each do |mod, items|
        NON_DELETE_DEPENDENCIES[mod].each do |dependency, column|
          non_delete_dependency_cleanup(non_delete_mod_map, mod, diff, dependency, column)
        end
        DELETABLE_DEPENDENCIES_LIST[mod].each do |dependency, column|
          non_delete_dependency_cleanup(non_delete_mod_map, mod, diff, dependency, column)
        end
        DELETE_DEPENDENT_MODIFICATION[mod].each do |dependency, column_list|
          dependent_data = diff[dependency]
          next unless dependent_data
          dependent_changes = Account.current.v2_prod? ? dependent_data[OPERATION_CONFLICT] : dependent_data[OPERATION_MODIFIED]
          next unless dependent_changes
          dependent_changes.each do |file_name, content|
            id = get_id_from_file(file_name.to_s)
            content.delete_if { |k, v| k.in?(column_list) } if items.include?(id)
          end
        end
      end
    end

    def clean_up_unwanted_changes(diff_hash)
      TRASFORMER_DIFF_CREATION_CLASSES.each do |model_class|
        transformer_class = ((model_class == TICKET_FIELD_MODEL || model_class == ITIL_FIELD_MODEL || model_class.eql?(SHARED_PL_MODEL) || model_class.eql?(HELPDESK_PL_MODEL)) ? FIELD_HANDLER_CLASS : model_class.demodulize)
        klass = Sandbox::Transformer.const_get("#{transformer_class}Transformer").new
        klass.transform_diff_creation_data(diff_hash,model_class)
      end
      diff_hash
    end

    def handle_sync_error_for_parent(diff_hash)
      wf_model = WORKFLOW_MODEL.underscore
      diff_hash[wf_model] ||= {}
      diff_hash[wf_model][OPERATION_SYNC_ERROR] ||= {}
      WORKFLOW_MODELS.each do |mod|
        next if wf_model.eql?(mod.underscore)
        data = diff_hash[mod.underscore]
        next unless data.present?
        data[OPERATION_SYNC_ERROR].each do |file_id, data_change|
          parent_id = get_parent_id_from_file(file_id.to_s)
          file_name = get_file_name_with_extn(parent_id)
          wf_model_data = diff_hash[wf_model]
          wf_model_data.each do |operation, changes|
            next if operation.eql?(OPERATION_ADDED) || operation.eql?(OPERATION_DELETED)
            wf_model_data[OPERATION_SYNC_ERROR][file_name] = changes[file_name].present? ? changes.delete(file_name) : {}
          end
        end
      end
    end

    def reject_nil_to_empty_changes(details)
      #This will clear values when values is changed from nil to ""
      details.reject!{|k,v|  v[0].to_s == v[1].to_s}
    end

    def perform_sync_error(mod_name, prod_cont, sb_cont, anst_cont, operation)
      # operation = OPERATION_MODIFIED
      column_list = DEPENDENT_JSON_COLUMN_MAP[mod_name]
      return operation unless column_list.present?
      column_list.each do |col|
        modify_ancestor_data_for_migration(anst_cont[col]) if mod_name.eql?(WORKFLOW_EVENT_MODEL.underscore) && col.eql?(:data)
        operation = OPERATION_SYNC_ERROR if (anst_cont[col] != prod_cont[col]) && (anst_cont[col] != sb_cont[col])
        # next if (anst_cont[col] == prod_cont[col]) || (anst_cont[col] == sb_cont[col]) || (sb_cont[col] == prod_cont[col])
        # operation = OPERATION_SYNC_ERROR
      end
      operation
    end

    def modify_ancestor_data_for_migration(ancestor_data)
      return if ancestor_data[:events].blank?
      ancestor_data[:events].each do |event|
        next if event[:field_type].blank?
      end
    end

    def ignore_choice_id(sand_box_content, ancestor)
      filter_choices_keys(sand_box_content[:fields], CATALOG_ITEM_SYMBOL)
      filter_choices_keys(ancestor[:fields], CATALOG_ITEM_SYMBOL)
      Hashdiff.diff(ancestor, sand_box_content, use_lcs: !Account.current.diff_without_lcs?).empty?
    end

    def perform_conflict_operation(mod_name, diff_details, prod_content, sand_box_content, ancestor, operation)
      return [operation, diff_details] if operation.eql?(OPERATION_SYNC_ERROR)
      if FORMSERV_MODELS.include?(mod_name.camelize)
        is_schema_conflict = false
        is_schema_conflict = same_schema_property_modified?(prod_content, sand_box_content, ancestor) if FORMSERV_MODELS_WITH_SCHEMA.include?(mod_name.camelize)
        return [nil, nil] if mod_name.eql?(CATALOG_ITEM_SYMBOL.to_s) && ignore_choice_id(sand_box_content.deep_dup, ancestor.deep_dup)
        operation = ( is_schema_conflict || same_field_property_modified?(prod_content, sand_box_content, ancestor) ) ? OPERATION_CONFLICT : OPERATION_MODIFIED
      elsif mod_name.camelize.in?(POSITION_COLUMN_MODELS) && (diff_details.keys - [:position]).empty?
        operation = OPERATION_MODIFIED
      elsif mod_name.eql?(WORKFLOW_MODEL.underscore) && ((diff_details.keys - [:position, :status]).length == 0)
        operation = OPERATION_MODIFIED if !diff_details.key?(:status) || diff_details[:position]&.first&.nil? || diff_details[:position]&.last&.nil?
      elsif mod_name.eql?(USER_MODEL.underscore) || mod_name.eql?('role') || mod_name.eql?(AGENT_GROUP_MODEL.underscore) || mod_name.eql?(AGENT_MODEL.underscore)
        operation = OPERATION_MODIFIED if diff_details[:privileges_adv] || diff_details[:privileges] || diff_details[:scopes] || diff_details[:report_privileges]
      elsif mod_name.eql?(ITIL_FIELD_MODEL.underscore) && diff_details.length.eql?(1) && diff_details.key?(:field_options)
        operation = OPERATION_MODIFIED
      elsif mod_name.eql?(BUSINESS_OBJECT_UNDERSCORE_STR)
        is_schema_conflict = same_property_modified?(prod_content, sand_box_content, ancestor)
        is_schema_conflict ||= false
        operation = is_schema_conflict ? OPERATION_CONFLICT : OPERATION_MODIFIED
      elsif mod_name.eql?(OBJECT_RECORDS_MODEL.underscore)
        ancestor_data = ancestor.except(*BO_RECORDS_CONFLICT_IGNORE)
        prod_data = prod_content.except(*BO_RECORDS_CONFLICT_IGNORE)
        sb_data = sand_box_content.except(*BO_RECORDS_CONFLICT_IGNORE)
        if (Hashdiff.diff(ancestor_data, prod_data).empty? || Hashdiff.diff(ancestor_data, sb_data).empty? ||
            Hashdiff.diff(prod_data, sb_data).empty?) || !(same_property_modified?(prod_data, sb_data, ancestor_data))
          # operation is modified if conflict is due to bo_updated_at, bo_updated_by
          operation = OPERATION_MODIFIED
        else
          return [nil, nil] if ignorable_records?(ancestor_data, prod_data, sb_data)
        end
      else
        sb_diff = {}
        prod_diff = {}
        hash_diff(ancestor, sand_box_content, sb_diff)
        hash_diff(ancestor, prod_content, prod_diff)
        reject_nil_to_empty_changes(sb_diff)
        reject_nil_to_empty_changes(prod_diff)
        conflict_columns = (prod_diff.keys & sb_diff.keys)
        if conflict_columns.any?
          conf_columns = conflict_columns.select {|c| prod_diff[c] != sb_diff[c] }
          operation = conf_columns.any? ? :conflict : :modified
          # diff_details.select!{|k,v| k.in?(conflict_columns)}
        else
          operation = :modified
          diff_details.replace(sb_diff)
        end
      end
      [operation, diff_details]
    end

    def check_field_option_change(diff_details)
      options = diff_details.delete(:field_options)
      if options.present?
        prod_data = begin
                      JSON.load(options[0]) || {}
                    rescue => e
                      {}
                    end
        prod_data.delete("meta")
        sandbox_data  = begin
                          JSON.load(options[1]) || {}
                        rescue => e
                          {}
                        end
        sandbox_data.delete("meta")
        diff_details[:field_options] = [prod_data.to_json, sandbox_data.to_json] unless prod_data.eql?sandbox_data
      end
    end

    def get_diff_content(prod_account_id, sandbox_account_id, diff_type = nil, regenerate = false)
      begin
        workspace_display_id = Workspace.current.display_id
        sb_job_args = {job_type: SandboxJob::JOB_TYPES[:diff_calculation], sandbox_account_id: sandbox_account_id, account_id: prod_account_id, workspace_id: workspace_display_id}
        sandbox_job = SandboxJob.where(sb_job_args).last
        if regenerate || !sandbox_job.present?
          types = SandboxJob::JOB_TYPES
          job_types = [types[:data_to_file_prod], types[:data_to_file_sandbox], types[:diff_calculation], types[:merge_branch], types[:sync_sandbox], types[:resolve_conflict], types[:validate_sandbox]]
          if sandbox_job.present?
            clean_sandbox_job_table(prod_account_id, sandbox_account_id, job_types, workspace_display_id)
            cleanup_diff_files(sandbox_account_id, workspace_display_id) if regenerate
          end
          initiate_enqueue(prod_account_id, sandbox_account_id, job_types[0..2])
          diff_queued_status
        else
          case sandbox_job.status
            when SandboxJob::STATUSES[:completed]
              read_diff_from_s3(prod_account_id, sandbox_account_id, diff_type, false, workspace_display_id)
            when SandboxJob::STATUSES[:in_progress]
              diff_queued_status
            when SandboxJob::STATUSES[:error]
              { status: DIFF_ERROR }
          end
        end
      rescue => e
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        Rails.logger.info "Error while getting diff content for Sandbox  account id - #{sandbox_account_id}\nError Message - #{error_msg}"
        NewRelic::Agent.notice_error(e,{:description =>"Error while getting diff content for Sandbox  account id - #{sandbox_account_id}\nError Message - #{e.message}"})
      end
    end

    def read_diff_from_s3(prod_account_id, sandbox_account_id, type, plain = false, workspace_display_id = nil)
      content_path = diff_content_path(prod_account_id, sandbox_account_id, type, workspace_display_id)
      diff = CloudAdapter::Storage.read(content_path, S3_CONFIG[:bucket])
      return diff if plain
      branch_diff = YAML.load(diff).deep_symbolize_keys!
      return branch_diff unless type.nil?
      remove_ignorable_conflict(branch_diff)
    end

    def remove_ignorable_conflict(branch_diff)
      IGNORE_CONFLICT_MODEL_CLASSES.each do |model_class|
        conflict = branch_diff[model_class][OPERATION_CONFLICT] unless branch_diff[model_class].nil?
        next if conflict.nil?
        branch_diff[model_class][OPERATION_MODIFIED] ||= {}
        conflict.each do |id, value|
          status_only = value.keys
          if status_only.length == 1 and :status.in?(status_only)
            branch_diff[model_class][OPERATION_MODIFIED][id] = branch_diff[model_class][OPERATION_CONFLICT].delete(id)
          else
            branch_diff[model_class][OPERATION_CONFLICT].delete(id)
          end
        end
        branch_diff[model_class].delete(OPERATION_CONFLICT) if branch_diff[model_class][OPERATION_CONFLICT].blank?
      end
      branch_diff
    end

    def hash_diff(a, b, diff_details)
      a.each do |k, v|
        next if(v == b[k])
        diff_details[k] = [v, b[k]]
      end
    end

    def diff_queued_status
      { status: DIFF_QUEUED, message: I18n.t('sandbox.diff_queued')}
    end

    def extend_sandbox_expiry(prod_account_id, extn)
      sb_account_id = nil
      expiry_date = nil
      response = nil
      Sharding.select_shard_of(prod_account_id) do
        account = Account.fetch_by_id(prod_account_id)
        config = account.get_sandbox_config
        sb_account_id = account.sandbox_account_id
        expiry_date = config.config[:sandbox][:expiry_date]
        expiry_date += extn.days
        # rubocop:disable Style/GuardClause
        # removed dequeue part to kairos for already sceduled because deleted value is not changing when delete & update with new time limit.
        # When we update directly without dequeue, latest timestamp will be set.
        sb_job = search_sandbox_job(prod_account_id, sb_account_id, SandboxJob::JOB_TYPES[:account_creation], SandboxJob::STATUSES[:completed]).first
        Sidekiq::ScheduledSet.new.find_job(sb_job.additional_data[:expiry_job_id]).delete if sb_job.additional_data[:expiry_job_id]
        args = {method: "enque_job", id: prod_account_id, scheduled_time:expiry_date.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: prod_account_id, create_tag: false, sandbox_account_id: sb_account_id, to_invoke: 'sandbox_destroy'}}
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
        response = call_kairos(prod_account_id)
        kairos_response = JSON.parse(response)
        unless response.code == 200 && kairos_response["scheduled_time"] == expiry_date && kairos_response["deleted"] == 1
          Rails.logger.info "Error in kairos scheduling Response code : #{response.code} , Kairos ST: #{kairos_response["scheduled_time"]}, Jobstatus: #{kairos_response["deleted"]} ,FS ST : #{expiry_date}"
          return
        end
        # rubocop:enable Style/GuardClause
        config.config[:sandbox][:expiry_date] = expiry_date
        config.save
      end
      Sharding.select_sandbox_shard do
        sb_account = Account.fetch_by_id(sb_account_id)
        config = sb_account.get_sandbox_config
        config.config[:prod][:expiry_date] = expiry_date
        config.save
      end
    end

    def change_diff_sandbox_job_status(prod_account_id, sandbox_account_id, current_status, to_status)
      sandbox_jobs = search_sandbox_job(prod_account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:diff_calculation], current_status, Workspace.current.display_id)
      sandbox_jobs.update_all(status: to_status) if sandbox_jobs.present?
    end

    private
    
    def handle_diff_ignorable_column(mod_name, diff_details)
      return diff_details unless DIFF_IGNORE_LIST.include?(mod_name) && (diff_details.keys & DIFF_IGNORE_LIST[mod_name]).present?
      DIFF_IGNORE_LIST[mod_name].each do |column|
        diff_details.delete(column) if diff_details.key?(column)
      end
      diff_details
    end

    def clean_sandbox_job_table(prod_account_id, sandbox_account_id, job_types, workspace_id = nil)
      sandbox_jobs = search_sandbox_job(prod_account_id, sandbox_account_id, job_types, SandboxJob::STATUSES.values, workspace_id)
      sandbox_jobs.delete_all if sandbox_jobs.present?
    end

    def initiate_enqueue(prod_account_id,sandbox_account_id, job_types)
      job_types.each do |job_type|
        create_sandbox_job(prod_account_id, sandbox_account_id, job_type, Workspace.current.display_id)
      end
      Rails.logger.info "Sandbox account belongs to v2 - #{Account.current.v2_prod?} - sandbox config - #{Config.sandbox_config.inspect}"
      SidekiqWorker.enqueue(Sandbox::WorkspaceDiffWorker, {account_id: sandbox_account_id, workspace_display_id: Workspace.current.display_id})
    end

    def non_delete_dependency_cleanup(non_delete_mod_map, parent_mod, diff, dependency, column)
      dependent_data = diff[dependency]
      return if dependent_data.blank? || dependent_data[OPERATION_DELETED].blank?
      items = non_delete_mod_map[parent_mod]
      dependent_deletions = dependent_data[OPERATION_DELETED]
      deleted_items = []
      dependent_deletions.each do |file, data|
        if items.include?(data[column])
          deleted_items << data[:id]
          dependent_deletions.delete(file)
        end
      end
      if deleted_items.present? && NON_DELETE_DEPENDENCIES_NEST[dependency].present?
        nest_map = {
          dependency => deleted_items
        }
        NON_DELETE_DEPENDENCIES_NEST[dependency].each do |nest_dependency, column_name|
          non_delete_dependency_cleanup(nest_map, dependency, diff, nest_dependency, column_name)
        end
      end
    end

    def pre_data_migration_activities
      current_account = Account.current
      sandbox_account_id = current_account.sandbox_account_id
      Account.reset_current_account
      flag_config_lists = []
      Sharding.select_sandbox_shard do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        flag_config_lists = Sandbox::Constants::FLAG_CONFIGS.select {|flag_config| sandbox_account.safe_send("#{flag_config}?")}
      end
      Account.reset_current_account
      current_account.make_current
      flag_config_lists.each {|flag_config| current_account.safe_send("enable_#{flag_config}!")}
    end

    def check_sync_error(prod_data, sandbox_data, ancestor_data, operation)
      ancestor_keys = ancestor_data.except(*BO_FIELDS_CONFLICT_IGNORE).keys
      return operation unless ancestor_keys.present?
      ancestor_keys.each do |col|
        operation = OPERATION_SYNC_ERROR if (ancestor_data[col] != prod_data[col]) && (ancestor_data[col] != sandbox_data[col])
      end
      operation
    end

    def call_kairos(prod_account_id)
      args = {id: prod_account_id , partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'sandbox_destroy'}}
      response = KairosWrapper.get_job(args)
      response
    end

    def permissible_ws?
      privileged_workspace_from_cache = WorkspacePrivilege.where(user_id: User.current.id).pluck(:workspace_id) # use current_user.privileged_workspace_from_cache
      return Workspace.current.display_id.in?(privileged_workspace_from_cache)
    end

    def set_shard_status_not_found
      cloned_account_id = Thread.current[:cloned_account_id]
      return unless (shard_mapping = ShardMapping.fetch_by_account_id(cloned_account_id))
      shard_mapping.update(status: ShardMapping::STATUS_CODE[:not_found])
    end
  end
end
