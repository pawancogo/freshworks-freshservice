module ImportUtil

	MAX_FAILED_DISPLAY_COUNT = 100
	FILE_SIZE_ERROR = "File size greater than 10 MB"	
	ROW_NUM = 2 # available in import csv util. Moving the constant here as well.

	def store_file(import_key, folder = nil)
		file_field = params[:file]
		raise FILE_SIZE_ERROR if params[:file].size > 10.megabytes
		if folder
			file_path  = "csv_#{Account.current.id}/#{folder}/#{Time.now.to_i}/#{file_field.original_filename}"
		else
			file_path  = "csv_#{Account.current.id}/#{Time.now.to_i}/#{file_field.original_filename}"
		end
		CloudAdapter::Storage.store(file_path, file_field.tempfile, S3_CONFIG[:bucket], content_type: file_field.content_type)
		session[import_key] = {}
		session[import_key][:file_name] = file_field.original_filename
		session[import_key][:file_path] = file_path
	end

	def read_file file_location, header = false, count_rows = false, sanitize_values = false
		@rows = []
		CSVBridge.parse(content_of(file_location,S3_CONFIG[:bucket]), skip_blanks: true).each_with_index do |row, index|
			next if row.compact.blank?
			row = row.collect {|value| RailsFullSanitizer.sanitize(value).to_s} if sanitize_values && index <= 1 #to sanitize values displayed while mapping values
			@rows << row
		end
		rescue => e
			Rails.logger.error "Error while reading csv data ::#{e.message}\n#{e.backtrace.join("\n")}"
			NewRelic::Agent.notice_error(e, {:description => "The file format is not supported. Please check the CSV file format!"})
		raise e
	end

	def fields_mapped?(import_key)
		@file_name = session[import_key][:file_name]
		@file_location = session[import_key][:file_path]
		@items_count = session[import_key][:csv_count]
		session.delete(import_key)
		!params[:fields].blank?
	end

	def content_of file_location,bucket_name
		csv_file = CloudAdapter::Storage.read(file_location, S3_CONFIG[:bucket])
    	csv_file.force_encoding('utf-8').encode('utf-16', :undef => :replace, :invalid => :replace, :replace => '').encode('utf-8')
	end

	def cleanup_file(file_path)
		CloudAdapter::Storage.delete(file_path, S3_CONFIG[:bucket])
	end	

  def parse(params, field = nil)
	result = []	
		params.each do |key,value|
			if field.nil? || field.to_s == key.to_s
				check_values(value) do |k,v|
					result << ["#{key.to_s}#{k}", v]
				end
			end
		end
    result
  end

  def check_values(value, &block)
    result = []
    if ParamsHelper.hash_like?(value)
			value.each do |k,v|
				check_values(v) do |k2,v2|
					result << ["[#{k.to_s}]#{k2}", v2]
				end
			end
		else
			result << ["", value]
    end
    result.each do |arr|
      yield arr[0], arr[1]
    end
  end

end
