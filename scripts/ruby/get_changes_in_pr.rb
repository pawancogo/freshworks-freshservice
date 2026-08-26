def getChangesInPR(local_diff=true, base=nil)
  if local_diff
    response_content = `git diff --staged`
  else
    response_content = `git diff -r origin/#{base} HEAD`
  end
  response_content = response_content.sub("\\t"," ")
  contents = response_content.split("\"sha\":")
  files_with_line_numbers = []
  starting_line = 0
  lines_count = 0
  file_name = ""
  contents.each do |content|
    lines = content.split("\n")
    lines.each do |current_line|
      if(current_line.match?(/diff --git a\/.*b/))
        file_name = current_line.match(/diff --git a\/.*b/).to_a[0].split("a/")[1].split(" ")[0]
        next
      end
      if(current_line.include?("@@ "))
        patches = current_line.split("@@")
        patches.each do |patch|
          if(patch.match?(/^ .* $/))
            start_index = patch.index("+")
            end_index = patch.index(",", start_index)
            starting_line = patch[start_index+1..end_index-1].to_i
            lines_count = patch[end_index+1, patch.length()-1].to_i
            next
          end
        end
      end
      if current_line.start_with?("+ ")
        files_with_line_numbers << { file_name: file_name, line_no: starting_line, file_with_line: "#{file_name}:#{starting_line}", }
        starting_line = starting_line + 1
      elsif(current_line.start_with?("-"))
      elsif(current_line.include?("@@ "))
      else
        starting_line = starting_line + 1
      end
    end
  end
  files_with_line_numbers
end
