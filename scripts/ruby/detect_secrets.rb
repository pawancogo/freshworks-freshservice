require_relative "../ruby/get_changes_in_pr.rb"

def detect_secrets(local_diff=true, base=nil)
  files_with_line_numbers = getChangesInPR(local_diff, base)

  command = local_diff ? 'git diff --staged --name-only -z' : "git diff --name-only -r origin/#{base} HEAD -z"

  # need to remove this file api/lib/error_messages.yml from the below line
  output =`#{command} | xargs -0 fs-secrets-detector-hook --word-list 'config/exclude_secrets.yml' --exclude-files='Gemfile|lib/redis/redis_keys.rb|config/exclude_secrets.yml|config/locales/*|api/lib/error_messages.yml|config/memcached_keys.yml|frontend/translations/*|.*config/routes.*|brakeman.*|.*fontcustom.*|.*font/config.*|.*current-account.stories.mdx|frontend/mirage*' --exclude-lines 'token_url|token_status|install_token_host|pageToken|contentId|version|type_as_token|tokenizer|typeof.*(token|PASSWORD).*|Tokens'`

  output = output.split("\n")
  secrets_found = []

  output.each_with_index do |line, index|
    next unless line.include?('Location:')
    line_no = line.split('Location:')[1].strip
    secrets_found << { location: line,  secret_type: output[index - 1] } if files_with_line_numbers.select { |fl|  fl[:file_with_line] == line_no }.length.positive?
  end

  secrets_found_line = "Potential secrets about to be committed to git repo\n\n" if secrets_found.length.positive? # pragma: allowlist secret

  secrets_found.each do |secret|
    secrets_found_line += secret[:secret_type] + "\n"
    secrets_found_line += secret[:location] + "\n\n"
  end

  puts secrets_found_line
end
