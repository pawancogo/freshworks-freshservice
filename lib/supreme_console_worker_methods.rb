module SupremeConsoleWorkerMethods
  WRITE_OPERATIONS = [
    # Basic CRUD operations
    'create', 'update', 'delete', 'destroy', 'save', 'write', 'insert', 'upsert',
    # Rails counter operations
    'increment!', 'decrement!', 'increment_counter', 'decrement_counter', 'reset_counters',
    # Rails touch operations
    'touch', 'touch_all',
    # Sharding operations
    'run_on_master', 'run_on_primary',
    # Database direct operations
    'ActiveRecord::Base.connection.execute', 'exec_query', 'exec_update', 'exec_delete',
    'ActiveRecord::Base.connection.insert', 'ActiveRecord::Base.connection.update', 'establish_connection',
    # Rails migration operations
    'migrate', 'rollback', 'revert',
    # Rails schema operations
    'add_column', 'remove_column', 'change_column', 'rename_column',
    'add_index', 'remove_index', 'add_foreign_key', 'remove_foreign_key',
    'create_table', 'drop_table', 'rename_table', 'change_table',
    # Rails model operations
    'update_columns', 'update_column', 'update_attribute', 'update_attributes',
    'update_attributes!',
    # Redis operations
    'Redis.new',
    # Other Custom Classes And Operations
    'MigrationTemplates', 'enqueue', 'Lhm', 'migration_user_credentials', 'Mysql2::Client.new'
  ].freeze

# Accepts the key(file name ) and bucket name as arguments and executes the code in that file
  def dynamic_rubyscript_evaluation(args)
    # To fetch the code contained in the specific file from the specified bucket
    data = CloudAdapter::Storage.read(args[:path], args[:bucket_name], {region: PodConfig["GLOBAL_REGION"]})
    code_id = args[:path].split('_').last.split('.').first
    key_path = API_CONFIG_TOOLS[:code_console_file_path] + code_id +".txt" # Name the execution log file
    key_path = API_CONFIG_TOOLS[:code_console_file_path] + args[:output_path] if args[:output_path] # for flag addition and migration for squad stacks.
    begin
      if data.downcase.include?('lhm.') # Restricting LHM script execution for both Production & Staging
        output = "Lhm scripts cannot be run via Supreme. If this is not a LHM script, please remove the 'lhm' string(s) or else Please contact the DevOps team for LHM Migrations"
        result = 'Execution Error'
      elsif data.include?('RemoveBusySetJobWorker')
        output = "RemoveBusySetJobWorker cannot be enqueued via Supremeone. Please contact the SRE team to remove a sidekiq job from busy set"
        result = 'Execution Error'
      else
        if args[:code_operation_type] == 'write'
          # For write operations, proceed with normal execution
          output = with_captured_stdout do
            eval(data)
          end
          result = 'Code Executed'
        else
          # Check for write operations in the code using regex to avoid matching comments/logs
          has_write_operation = detect_write_operations_in_code(data)
          if has_write_operation
            output = 'Code designated as read-only must not include any write operations. Kindly eliminate all write operations from the code.'
            result = 'Execution Error'
          else
            output = with_captured_stdout do
              eval(data)
            end
            result = 'Code Executed'
          end
        end
      end
      CloudAdapter::Storage.store(key_path, output, args[:bucket_name], {region: PodConfig["GLOBAL_REGION"]})
      request_parameters = {id: code_id, result: result, app_name: 'freshservice'}
      Fdadmin::ApiCallsToInternalTools.make_api_request_to_internal_tools(:get, request_parameters, :api_path, API_CONFIG_TOOLS[:domain])
    rescue Exception => e
      output = e.to_s + e.backtrace.to_s
      CloudAdapter::Storage.store(key_path, output, args[:bucket_name], {region: PodConfig["GLOBAL_REGION"]})
      if args[:output_path]
        failed_folder_path = "#{API_CONFIG_TOOLS[:code_console_file_path]}#{code_id}/failed/#{args[:stack_name]}.txt"
        CloudAdapter::Storage.store(failed_folder_path, "failed", args[:bucket_name], {region: PodConfig["GLOBAL_REGION"]})
      end
      request_parameters = {:id => code_id ,:result => "Execution Error",:app_name => "freshservice"}
      Fdadmin::ApiCallsToInternalTools.make_api_request_to_internal_tools(:get, request_parameters, :api_path, API_CONFIG_TOOLS[:domain])
    end
  end

  private
    def with_captured_stdout
      original_stdout = $stdout
      $stdout = StringIO.new
      yield
      $stdout.string
    ensure
      $stdout = original_stdout
    end

    def detect_write_operations_in_code(code)
      # Remove string literals to avoid matching operations in strings
      code_without_strings = remove_string_literals(code)
      # Check for write operations in the cleaned code
      WRITE_OPERATIONS.any? { |op| code_without_strings.include?(op) }
    end

    def remove_string_literals(code)
      # Preserve code with interpolation
      return code if code.include?('#{')

      # Remove logger statements to avoid matching operations in log messages
      # Remove Rails.logger, logger, puts, print, p statements
      code = code.gsub(/Rails\.logger\.[a-z_]+\([^)]*\)/, '')
      code = code.gsub(/logger\.[a-z_]+\([^)]*\)/, '')
      code = code.gsub(/puts\s*\([^)]*\)/, '')
      code = code.gsub(/print\s*\([^)]*\)/, '')
      code = code.gsub(/p\s*\([^)]*\)/, '')

      # Remove single-line logger statements without parentheses
      code = code.gsub(/puts\s+[^;\n]+/, '')
      code = code.gsub(/print\s+[^;\n]+/, '')
      code = code.gsub(/p\s+[^;\n]+/, '')

      code
    end
end