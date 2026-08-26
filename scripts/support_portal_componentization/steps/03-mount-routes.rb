file_path = "config/routes/components.rb"

# Specify the line to add
line_to_add = "  mount Support::Engine => '/', as: :support_engine\n"

# Specify the line after which to add the new line
target_line = "mount DevopsPlatform::Engine => '/', as: :devops_platform_engine"

# Read the Gemfile
lines = File.readlines(file_path)

# Find the index of the target line
target_index = lines.index { |line| line.include?(target_line) }

# Insert the new line after the target line
if target_index
  lines.insert(target_index + 1, line_to_add)
else
  puts "Target line not found."
  exit
end

# Write the modified content back to the Gemfile
File.open(file_path, 'w') do |file|
  file.puts lines
end

if(ENV['COMMIT'])
  system('git commit -am "Mount Routes changes"')

  # Check if the commit was successful
  if $?.success?
    puts "Mount Routes Changes committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end