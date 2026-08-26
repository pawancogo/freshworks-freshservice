require 'fileutils'
require_relative '../migration_utils'
# Specify the source and destination directories
source_directory = 'app/controllers/support'
destination_directory = 'components/support/app/controllers/support'

move_directory_contents(source_directory, destination_directory)

files_to_move = [
  ['app/controllers/support_controller.rb', 'components/support/app/controllers/support_controller.rb'],
  ['app/controllers/widgets/feedback_widgets_controller.rb', 'components/support/app/controllers/widgets/feedback_widgets_controller.rb'],
  ['app/controllers/activations_controller.rb', 'components/support/app/controllers/activations_controller.rb'],
  ['app/controllers/password_resets_controller.rb', 'components/support/app/controllers/password_resets_controller.rb']
]

files_to_move.each { |files| move_file(files[0], files[1]) }

if(ENV['COMMIT'])
  system('git add components/support/')
  system('git commit -am "Move Controllers"')

  # Check if the commit was successful
  if $?.success?
    puts "Move controller files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end