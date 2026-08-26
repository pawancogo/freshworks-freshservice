require 'rugged'
module Sandbox
  class WorkspaceGitClient < Sandbox::GitClient
    def initialize(repo_path)
      @email = Account.current.system_user_email
      @repo_url = SandboxConfig[Rails.env]['repo_url']
      @public_key = SandboxConfig[Rails.env]['public_key']
      @private_key = SandboxConfig[Rails.env]['private_key']
      @username = SandboxConfig[Rails.env]['username']
      @repo_path = repo_path
      @repo_git_path = "#{@repo_path}/.git"
      @repo_client = init_git_client
    end

    def init_git_client
      Rails.logger.info "workspace_diff_worker: initialize_repo path=#{@repo_path}"
      dir_exist?(@repo_path) ? empty_directory(@repo_path) : create_directory(@repo_path)
      run_git_command { run_command("git init #{@repo_path}") }
      raise "workspace_diff_worker: git_init_failed" unless File.directory?("#{@repo_git_path}")
      Rugged::Repository.new("#{@repo_git_path}")
    end

    def create_branch(branch_name)
      run_git_command { run_command("git checkout -b #{branch_name}") }
    end

    def clear_tracked_files
      run_git_command do
        run_command("git rm -rf #{@repo_path}")
        run_command("git reset")
      end
    end

    def get_differences(production_branch, sandbox_branch)
      run_git_command do
        raise "workspace_diff_worker: production_branch_branch_not_found" unless @repo_client.branches[production_branch].present?
        raise "workspace_diff_worker: sandbox_branch_not_found" unless @repo_client.branches[sandbox_branch].present?

        run_command("git checkout -f #{production_branch}")
        run_command("git merge -s resolve --no-commit --no-ff #{sandbox_branch}")
      end
      diff_changes
    end

    def commit_files(branch_name, options = {})
      Rails.logger.info("workspace_diff_worker: commmit_started branch=#{branch_name}")
      run_git_command do
        dir_path = File.join(@repo_path)
        file_index = 0
        remaining_file_count = file_count(dir_path)
        while remaining_file_count > 0
          current_batch = [COMMIT_BATCH_SIZE, remaining_file_count].min
          file_array = Dir.glob('**/*.txt')
          commit_chunk(branch_name, file_array[file_index..file_index + current_batch], 'Creating')
          file_index += current_batch
          remaining_file_count -= current_batch
        end
        commit_deleted_files(branch_name) if options[:diff]
      end
      Rails.logger.info("workspace_diff_worker: commmit_completed branch=#{branch_name}")
    end

    def commit_deleted_files(branch_name)
      Rails.logger.info("Commit for branch #{branch_name} is started!!")
      run_git_command do
        unless Rails.env.development?
          run_command("git config --global user.email '#{@email}'")
          run_command("git config --global user.name '#{AUTHOR}'")
        end
        run_command('git add .')
        run_command("git commit -m \"Updating Branch - #{branch_name}\" --allow-empty --author \"#{AUTHOR} <#{@email}>\"")
      end
      Rails.logger.info("Commit for branch #{branch_name} is completed!!")
    end
  end
end
