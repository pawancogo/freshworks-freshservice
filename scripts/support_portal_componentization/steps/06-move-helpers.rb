require 'fileutils'
require_relative '../migration_utils'

# Specify the source and destination directories
source_directory = 'app/helpers/support'

destination_directory = 'components/support/app/helpers/support'

move_directory_contents(source_directory, destination_directory)


#support_helper
destination_directory = 'components/support/app/helpers'
FileUtils.mv('app/helpers/support_helper.rb', destination_directory)

if(ENV['COMMIT'])
  system('git add components/support/')
  system('git commit -am "Move Suport Helpers"')

  # Check if the commit was successful
  if $?.success?
    puts "Move helper files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end