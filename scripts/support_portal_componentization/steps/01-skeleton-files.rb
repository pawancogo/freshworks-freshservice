require 'fileutils'

directory_path = 'components/support'

begin
  FileUtils.rm_rf(directory_path)
  # puts "Directory '#{directory_path}' and its contents removed successfully."
rescue => e
  puts "Error removing directory '#{directory_path}': #{e.message}"
end

# Define the list of source files and the destination directory
source_files = %w(
  app/controllers/support/application_controller.rb
  bin/rails
  lib/support/engine.rb
  lib/support.rb
  spec/spec_helper.rb
  support.gemspec
)
destination_dir = 'components/support/'

# Iterate through the list of source files
source_files.each do |source_file|
  destination_file_relative_path = source_file
  source_file = "scripts/support_portal_componentization/files/#{source_file}"
  # Check if the source file exists
  unless File.exist?(source_file)
    puts "Source file '#{source_file}' not found."
    next  # Move to the next iteration if the file doesn't exist
  end

  # Define the destination file path by combining the destination directory and the file name
  destination_file = File.join(destination_dir, destination_file_relative_path)

  # Create the destination directory if it doesn't exist
  FileUtils.mkdir_p(File.dirname(destination_file)) unless File.directory?(File.dirname(destination_file))


  # Move the file to the destination
  begin
    FileUtils.cp(source_file, destination_file)
  rescue => e
    puts "Error copying the file '#{source_file}': #{e.message}"
  end
end
if(ENV['COMMIT'])
  # Add untracked files to staging area
  system('git add components/support/')
  system('git commit -am "Skeleton files"')

  # Check if the commit was successful
  if $?.success?
    puts "Skeleton Files committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end