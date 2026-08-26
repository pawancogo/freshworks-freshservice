require 'fileutils'
require_relative '../migration_utils'
directories_to_move = [
  ['spec/controllers/support', 'components/support/spec/controllers/support'],
  ['spec/controllers/widgets', 'components/support/spec/controllers/widgets'],
  ['spec/lib/support', 'components/support/spec/lib/support']
]

directories_to_move.each {|dir| move_directory_contents(dir[0], dir[1])}

files_to_move = [
  ['spec/controllers/activations_controller_spec.rb', 'components/support/spec/controllers/activations_controller_spec.rb'],
  ['spec/controllers/password_resets_controller_spec.rb', 'components/support/spec/controllers/password_resets_controller_spec.rb'],
  ['spec/helpers/support/changes_helper_spec.rb', 'components/support/spec/helpers/support/changes_helper_spec.rb']
]

files_to_move.each do |files|
  move_file(files[0], files[1])
end

if(ENV['COMMIT'])
  system('git add components/support/')
  system('git commit -am "Move Specs"')

  # Check if the commit was successful
  if $?.success?
    puts "Move Spec files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
