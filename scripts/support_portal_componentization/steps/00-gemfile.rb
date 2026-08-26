file_path = "Gemfile"

# Specify the line to add
line_to_add = "  gem 'support'\n"

# Specify the line after which to add the new line
target_line = "gem 'devops_platform'"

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

# puts "Line added successfully."

if(ENV['COMMIT'])
  system('git commit -am "Gemfile changes"')

  # Check if the commit was successful
  if $?.success?
    puts "Gemfile Changes committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end