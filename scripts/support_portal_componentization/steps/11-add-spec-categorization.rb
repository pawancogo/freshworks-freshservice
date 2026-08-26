require_relative '../migration_utils'

patterns_to_replace = [
  [
    'spec/containers_with_specs.yml',
    "---",
    %Q{---
components_support:
  specs:
  - 'components/support/spec/**/*_spec.rb'}
  ],
  [
    'coverage.yml',
    '- lib/federated_search.rb',
    %Q{- lib/federated_search.rb
      - components/support}
  ]
  
]

patterns_to_replace.each { |pattern| replace_string_in_file(pattern[0], pattern[1], pattern[2]) }


containers_with_specs_path = 'spec/containers_with_specs.yml'

pattern = {
  start: "spec_group17",
  end: "./spec/controllers/support/v2/tickets_controller_spec.rb",
  end_offset: 1
}

delete_lines_between(containers_with_specs_path, pattern[:start], pattern[:end], pattern[:end_offset])


remove_lines_pattern = 
%w(spec/controllers/support/v2/profiles_controller_spec.rb
spec/controllers/support/approvals_controller_spec.rb
spec/controllers/support/articles_controller_spec.rb
spec/controllers/support/bot/announcements_controller_spec.rb
spec/controllers/support/bot/approvals_controller_spec.rb
spec/controllers/support/bot/items_controller_spec.rb
spec/controllers/support/bot/solutions_controller_spec.rb
spec/controllers/support/bot/tickets_controller_spec.rb
spec/controllers/support/catalog/items_controller_spec.rb
spec/controllers/support/catalog/requested_items_controller_spec.rb
spec/controllers/support/changes_controller_spec.rb
spec/controllers/support/employee_onboarding_controller_attachment_spec.rb
spec/controllers/support/employee_onboarding_controller_spec.rb
spec/controllers/support/folders_controller_spec.rb
spec/controllers/support/home_controller_spec.rb
spec/controllers/support/integrations/http_request_proxy_controller_spec.rb
spec/controllers/support/integrations/user_credentials_controller_spec.rb
spec/controllers/support/login_controller_spec.rb
spec/controllers/support/mobile/settings_controller_spec.rb
spec/controllers/support/notes_controller_spec.rb
spec/controllers/support/preview_controller_spec.rb
spec/controllers/support/profiles_controller_spec.rb
spec/controllers/support/signups_controller_spec.rb
spec/controllers/support/solution_folders_controller_spec.rb
spec/controllers/support/solutions_controller_spec.rb
spec/controllers/support/surveys_controller_spec.rb
spec/controllers/support/tickets_controller_spec.rb
spec/controllers/support/v2/announcements_controller_spec.rb
spec/controllers/support/v2/approvals_controller_spec.rb
spec/controllers/support/v2/catalog/items_controller_spec.rb
spec/controllers/support/v2/home_controller_spec.rb
spec/controllers/support/v2/requested_items_controller_spec.rb
spec/controllers/support/v2/solutions/articles_controller_spec.rb
spec/controllers/support/v2/solutions/folders_controller_spec.rb
spec/controllers/support/v2/solutions_controller_spec.rb
spec/controllers/support/v2/surveys_controller_spec.rb
spec/controllers/support/v2/user_assets_controller_spec.rb
spec/controllers/support/v2/users_controller_spec.rb
spec/helpers/support/changes_helper_spec.rb
spec/lib/support/**/*_spec.rb)

remove_lines_pattern.each { |match_string| remove_lines_in_file(containers_with_specs_path, match_string) }
if(ENV['COMMIT'])
  system('git commit -am "Add Spec Categorization"')

  # Check if the commit was successful
  if $?.success?
    puts "Add Spec Categorization committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
