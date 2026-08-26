require 'byebug'

# discard working directory changes
system('git checkout -- .')
system('git clean -df')

# Define the directory containing the Ruby files
directory_path = 'scripts/support_portal_componentization/steps'

# Get all Ruby files in the directory and sort them by file name
ruby_files = Dir.glob("#{directory_path}/*.rb").sort

# Iterate over each file and execute it
ruby_files.each do |file_path|
  puts "Running #{file_path}..."
  begin
    load file_path
    puts "Done."
  rescue Exception => e
    puts "Error running #{file_path}: #{e.message}"
  end
end


# to run
# BUNDLE=true COMMIT=true ruby scripts/support_portal_componentization/init.rb
# revert last n commits
# git reset --hard HEAD~13
# git reset --hard origin/lotr_spc_1
# rspec --pattern  'components/support/spec/**/*_spec.rb'
