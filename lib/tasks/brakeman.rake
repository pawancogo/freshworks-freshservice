namespace :brakeman do

  desc "Run Brakeman Summary Report"
  task :run_summary do |t|
    run_report
  end

  desc "Run Brakeman Full Report"
  task :run_full_report do |t|
    run_report(:brakeman_full_report)
  end

  

  def run_report(file_name = :brakeman_report_summary)
    if Rails.env.development?
      require 'brakeman'

      skip_files = Dir["app/*/{discussions,topics,forum,companies}/*"]
      files = ["#{Rails.root}/security/#{file_name}.html"]
      options = {:app_path => ".", :output_files => files, :skip_files => skip_files, :print_report => true, :quiet => :command_line, :additional_libs_path => ["./api"]}
      options.update({:summary_only => true}) unless file_name.eql?(:brakeman_full_report)
      Brakeman.run(options)
    end
  end
end
