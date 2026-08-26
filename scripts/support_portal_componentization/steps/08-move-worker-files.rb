require 'fileutils'
require_relative '../migration_utils'

directories_to_move = [
  ['app/workers/support', 'components/support/app/workers/support']
]

directories_to_move.each {|dir| move_directory_contents(dir[0], dir[1])}

if(ENV['COMMIT'])
  system('git add components/support/')
  system('git commit -am "Move Worker Files"')

  # Check if the commit was successful
  if $?.success?
    puts "Move Worker files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
