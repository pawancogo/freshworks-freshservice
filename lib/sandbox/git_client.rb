require 'rugged'
module Sandbox
  class GitClient
    include Sandbox::Helper::FileHelper
    include Sandbox::Constants
    include Sandbox::Utils

    attr_accessor :repo_client, :repo_url

    AUTHOR = 'System'
    DEFAULT_GIT_COMMIT = "0000000000000000000000000000000000000000"

    def initialize(repo_path, branch_name = nil)
      @email ||= Account.current.system_user_email
      @repo_url = SandboxConfig[Rails.env]['repo_url']
      @public_key = SandboxConfig[Rails.env]['public_key']
      @private_key = SandboxConfig[Rails.env]['private_key']
      @username = SandboxConfig[Rails.env]['username']
      @repo_path = repo_path
      clone_repo(branch_name) if empty_dir?(repo_path)
      repo_client
    end

    def repo_client
      Rails.logger.info "Initializing repo client with #{@repo_path} and path is #{File.directory?("#{@repo_path}/.git".freeze)}"
      @repo_client ||= Rugged::Repository.new("#{@repo_path}/.git".freeze) if File.directory?("#{@repo_path}/.git".freeze)
      @repo_client
    end

    def clone_repo(branch_name)
      Rails.logger.info 'Cloning is started...'
      command = "git clone #{@repo_url} "
      command << " --branch #{branch_name} --single-branch " if branch_name
      command << " '#{@repo_path}'"
      run_command(command)
      Rails.logger.info 'Cloning is ended...'
    end

    def credentials
      Rugged::Credentials::SshKey.new(privatekey: @private_key, publickey: @public_key, passphrase: '', username: @username)
    end

    def create_branch(branch_name, options = {publish: false})
      run_git_command do
        run_command("git checkout -b #{branch_name}")
        push_branch(branch_name, options) if options[:publish].present?
      end
      Rails.logger.info("Branch with name #{branch_name} is created with publish #{options[:publish]}")
      branch_name
    end

    def commit_deleted_files(branch_name)
      Rails.logger.info("Commit for branch #{branch_name} is started!!")
      run_git_command do
        unless Rails.env.development?
          run_command("git config --global user.email '#{@email}'")
          run_command("git config --global user.name '#{AUTHOR}'")
        end
        run_command('git add .')
        run_command("git commit -m \"Updating Branch - #{branch_name}\" --author \"#{AUTHOR} <#{@email}>\"")
      end
      Rails.logger.info("Commit for branch #{branch_name} is completed!!")
    end

    def commit_files(branch_name, options = {})
      operation = options[:initial_commit] ? 'Creating' : 'Updating'
      begin_message = "Commit for branch #{branch_name} is started!!"
      puts begin_message
      Rails.logger.info(begin_message)
      run_git_command do
        dir_path = File.join(@repo_path)
        file_index = 0
        remaining_file_count = file_count(dir_path)
        while remaining_file_count > 0  do
          current_batch = [COMMIT_BATCH_SIZE, remaining_file_count].min
          file_array = Dir.glob('**/*.txt')
          commit_chunk(branch_name, file_array[file_index..file_index + current_batch], operation)
          file_index += current_batch
          remaining_file_count -= current_batch
        end
        commit_deleted_files(branch_name) if options[:diff]
        push_branch(branch_name, options)
      end
      complete_message = "Commit for branch #{branch_name} is completed!!"
      puts complete_message
      Rails.logger.info(complete_message)
    end

    def push_branch(branch_name, options)
      raise 'Branch push not allowed for v2 sandbox' if Account.current.present? && (Account.current.v2_prod? || Account.current.v2_sandbox?)
      run_git_command do
        resp = false
        3.times do
          resp = system("git push origin #{branch_name}") unless resp
          resp ? break : (sleep 2)
        end
        raise 'Branch not pushed' if !resp && options[:sb_create]
      end
    end

    def get_differences(prod_branch, sandbox_branch)
      run_git_command do
        prod_tracked = repo_client.branches.first.name.eql?(prod_branch)
        co_branch = prod_tracked ? sandbox_branch : prod_branch
        run_command("git fetch origin #{co_branch}")
        run_command("git ls-remote --heads origin #{co_branch}")
        run_command("git checkout -b #{co_branch} FETCH_HEAD")

        run_command("git checkout #{prod_branch}") if prod_tracked
        run_command("git merge -s resolve #{sandbox_branch} --no-commit --no-ff")
      end
      diff_changes
    end

    def account_clone_diff(source, destination)
      run_git_command do
        run_command("git checkout #{source}")
        run_command("git merge -s resolve #{destination} --no-commit --no-ff")
      end
      diff_changes
    end

    def diff_changes
      diff = repo_client.head.target.tree.diff(repo_client.index)
      diff_changes = {}
      diff_changes[:modified] = diff.deltas.select { |d| d.status == :modified }.map { |d| { d.old_file[:path] => [d.old_file[:oid], d.new_file[:oid]] } }.inject(:merge)
      diff_changes[:deleted] = diff.deltas.select { |d| d.status == :deleted }.map { |d| { d.old_file[:path] => [d.old_file[:oid], d.new_file[:oid]] } }.inject(:merge)
      diff_changes[:added] =  diff.deltas.select { |d| d.status == :added }.map { |d| { d.old_file[:path] => [d.old_file[:oid], d.new_file[:oid]] } }.inject(:merge)
      diff_changes[:conflict] = handle_conflicts
      diff_changes
    end

    def handle_conflicts
      conflicts = {}
      repo_client.index.conflicts.each do |d|
        prod = d[:ours].try(:[], :oid) || ANCESTOR_COMMIT_DEFAULT
        sandbox = d[:theirs].try(:[], :oid) || ANCESTOR_COMMIT_DEFAULT
        ancestor = d[:ancestor].try(:[], :oid)
        anst_path = d[:ancestor].try(:[], :path)
        unless ancestor
          ancestor = prod
          anst_path = d[:ours].try(:[], :path)
        end
        ancestor = prod unless ancestor
        conflicts[anst_path] = [prod, sandbox, ancestor]
      end
      conflicts
    end

    def get_root_commit_id(file_name)
      resp = ''
      run_git_command do
        resp << `git log --oneline #{file_name}`
      end
      commit_id = resp.split("\n").map { |f| f.split(' ')[0] }.last
      repo_client.lookup(commit_id).diff(paths: [file_name]).deltas.first.old_file[:oid]
    end

    def get_commit_content(commit_id)
      begin
        return {}.json if commit_id == DEFAULT_GIT_COMMIT
        repo_client.lookup(commit_id).content
      rescue
        return {}.to_json
      end
    end

    def checkout_branch(branch_name)
      run_git_command do
        run_command("git checkout -f #{branch_name}")
        run_command('git pull')
      end
    end

    def create_tag(tag, branch)
      run_git_command do
        run_command("git tag #{tag} #{branch}")
        run_command("git push origin #{tag}")
      end
      end

    private

    def commit_chunk(branch_name, file_name_list, operation)
      return unless file_name_list.present?
      file_list = file_name_list.join(' ')
      run_command("git add #{file_list}")
      if Rails.env.test?
        run_command("git config --global user.email '#{@email}'")
        run_command("git config --global user.name '#{AUTHOR}'")
      end
      run_command("git commit -m \"#{operation} Branch - #{branch_name}\" --author \"#{AUTHOR} <#{@email}>\"")
      Rails.logger.debug("Commit is successful for #{file_name_list}")
     end

    def run_git_command
      create_directory(@repo_path) unless dir_exist?(@repo_path)
      Dir.chdir @repo_path
      yield
      Dir.chdir Rails.root
     end

    def run_command(command)
      system(command)
      Rails.logger.debug("Executed the command - #{command}")
     end
  end
end
