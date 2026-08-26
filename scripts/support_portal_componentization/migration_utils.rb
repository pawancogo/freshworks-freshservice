
def move_file(source_file, destination_file)
  # Extract destination_dir from file paths
  destination_dir = File.dirname(destination_file)

  # Create the destination directory if it doesn't exist
  FileUtils.mkdir_p(destination_dir) unless Dir.exist?(destination_dir)

  # Move the file from the source directory to the destination directory
  FileUtils.mv(source_file, destination_file)
  # puts "Moved #{source_file} to #{destination_file}"
end

def move_directory_contents(source_directory, destination_directory)
  # Create the destination directory if it doesn't exist
  FileUtils.mkdir_p(destination_directory)

  # Copy the contents of the source directory to the destination directory
  FileUtils.cp_r(Dir.glob("#{source_directory}/*"), destination_directory)

  # Remove the source directory
  FileUtils.rm_rf(source_directory)
end

def replace_string_in_file(file_path, old_string, new_string)
  # Read the content of the file
  content = File.read(file_path)

  # Replace the old string with the new string
  new_content = content.gsub(old_string, new_string)

  # Write the modified content back to the file
  File.open(file_path, 'w') { |file| file.write(new_content) }
end

def delete_lines_between(
    file_path,
    start_pattern,
    end_pattern,
    end_offset = 0
  )
  # Read the contents of the file into an array of lines
  lines = File.readlines(file_path)

  # Find the index of the start pattern
  start_index = lines.find_index { |line| line.include?(start_pattern) }

  # Find the index of the end pattern
  end_index = lines.find_index { |line| line.include?(end_pattern) }

  # Delete lines between start(inclusive) and end(exclusive)
  lines.slice!(start_index...(end_index + end_offset.to_i))

  # Write the modified lines back to the file
  File.open(file_path, "w") { |file| file.puts lines }
end


def copy_lines_between_patterns(patterns)
  output_file_path = 'components/support/config/routes.rb'

  destination_dir = File.dirname(output_file_path)

  # Create the destination directory if it doesn't exist
  FileUtils.mkdir_p(destination_dir) unless Dir.exist?(destination_dir)
  block_lines = []
  patterns.each do |pattern|
    file_path = pattern[:file_path]
    start_pattern = pattern[:start]
    end_pattern = pattern[:end]
    end_offset = pattern[:end_offset]
    inside_block = false
    # Open the input file for reading
    File.open(file_path, 'r') do |input|
      input.each_line do |line|
        if line.match(/#{Regexp.escape(start_pattern)}/)
          inside_block = true
        end

        if inside_block
          block_lines << line  # Collect lines inside the block

          if line.match(/#{Regexp.escape(end_pattern)}/)
            end_offset.times { block_lines << input.gets }  # Read additional lines based on end_offset
            inside_block = false
          end
        end
      end
    end
  end
  # Write collected block lines to a new file
  output_file_path = 'components/support/config/routes.rb'

  destination_dir = File.dirname(output_file_path)

  # Create the destination directory if it doesn't exist
  FileUtils.mkdir_p(destination_dir) unless Dir.exist?(destination_dir)

  
  File.open(output_file_path, 'a') do |output|
    output.puts("# frozen_string_literal: true")
    output.puts("Helpkit::Application.routes.draw do")
    block_lines.each { |line| output.puts line }
    output.puts("end\n")
  end

  puts "Copied lines to #{output_file_path}"
end

def remove_lines_in_file(file_path, match_string)
  lines = File.readlines(file_path)

  # Filter out lines that contain the match_string
  filtered_lines = lines.reject { |line| line.include?(match_string) }

  # Write the filtered lines back to the file
  File.open(file_path, 'w') do |file|
    filtered_lines.each { |line| file.puts(line) }
  end
end