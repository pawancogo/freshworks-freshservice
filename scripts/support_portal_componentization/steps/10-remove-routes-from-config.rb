require 'byebug'
require_relative '../migration_utils'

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

patterns.each { |pattern| delete_lines_between(pattern[:file_path], pattern[:start], pattern[:end], pattern[:end_offset]) }

if(ENV['COMMIT'])
  system('git commit -am "Remove support routes from config/routes.rb"')

  # Check if the commit was successful
  if $?.success?
    puts "Remove support routes from config/routes.rb committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
