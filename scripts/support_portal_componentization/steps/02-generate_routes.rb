require 'fileutils'

require_relative '../migration_utils'

# Example usage:
patterns = [
  {
    file_path: "config/routes.rb",
    start: "# For Native Mobile, this is how api is used in Native Mobile, can be removed once most users moved to new versions",
    end: "controller: 'integrations/user_credentials', action: 'oauth_install', as: :user_oauth_install",
    end_offset: 2
  },
  {
    file_path: "config/routes.rb",
    start: "namespace :widgets do",
    end: "get :thanks",
    end_offset: 4
  },
  {
    file_path: "config/routes.rb",
    start: "resources :password_resets, :except => [:index, :show, :destroy]",
    end: "resources :password_resets, :except => [:index, :show, :destroy]",
    end_offset: 1
  },
  {
    file_path: "config/routes.rb",
    start: "resources :activations do",
    end: "put :mark_user_as_verified",
    end_offset: 3
  }
]

copy_lines_between_patterns(patterns)

if(ENV['COMMIT'])
  # Add untracked files to staging area
  system('git add components/support/')
  system('git commit -am "Generate Routes"')

  # Check if the commit was successful
  if $?.success?
    puts "Routes committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end