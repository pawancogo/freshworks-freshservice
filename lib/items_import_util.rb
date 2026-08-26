module ItemsImportUtil 
	include ImportCsvUtil

	FILE_SIZE_ERROR = "File entries count greater than 1000"

	def read_file file_location, header = false
		@rows = []
		acc_subs = Account.current.subscription
		block_bulk_import = (!acc_subs.active? || acc_subs.sprout?)
		CSVBridge.parse(content_of(file_location,S3_CONFIG[:bucket])) do |row|
			next if row.blank?
			@rows << row
			raise FILE_SIZE_ERROR if block_bulk_import && header && @rows.size > 1001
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