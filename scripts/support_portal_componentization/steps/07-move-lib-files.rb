require 'fileutils'
require_relative '../migration_utils'

directories_to_move = [
  ['lib/support', 'components/support/lib/support'],
  ['lib/bot', 'components/support/lib/bot']
]

directories_to_move.each {|dir| move_directory_contents(dir[0], dir[1])}

if(ENV['COMMIT'])
  system('git add components/support/')
  system('git commit -am "Move lib"')

  # Check if the commit was successful
  if $?.success?
    puts "Move Lib files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
