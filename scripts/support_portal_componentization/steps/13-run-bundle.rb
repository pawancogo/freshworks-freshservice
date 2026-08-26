if ENV['BUNDLE']
  system('bundle')
  if(ENV['COMMIT'])
    system('git add Gemfile.lock && git commit -m "Add Gemfile.lock"')

    # Check if the commit was successful
    if $?.success?
      puts "Gemfile.lock Changes committed successfully."
    else
      puts "Error: Failed to commit changes."
    end
  end
end