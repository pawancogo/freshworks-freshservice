# frozen_string_literal: true

# This class allows adding files to a zip archive and generates the zip file as output.
# Use the add_file method to pass the file name and content as arguments.
# The generate_zip method returns the generated zip file as a string.

class ZipGenerator
  def initialize
    @files = []
  end

  def add_file(name, content)
    @files << [name, content]
  end

  def generate_zip
    Zip::OutputStream.write_buffer do |zip|
      @files.each do |name, content|
        zip.put_next_entry("#{name}.txt")
        zip.write content.to_s
      end
    end.string
  end
end
