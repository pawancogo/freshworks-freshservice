# frozen_string_literal: true
require 'csv'

class PopulateSaasDirectory
	ALLOWED_HEADERS = %w(name publisher_name image_data official_url category alternate_names description is_suite)
	TYPE_MAPPING = {
		"description" => :text,
		"is_suite" => :boolean,
		"category" => :array,
		"alternate_names" => :array
	}
	MAX_STRING_LENGTH = 255
	MAX_TEXT_LENGTH = 2000
	DEFAULT_S3_BUCKET = "fs-supreme"

	def add_software(file_name, bucket = nil)
		failed_records = []
		begin
			csv_file = CloudAdapter::Storage.read(file_name, bucket || DEFAULT_S3_BUCKET, {region: PodConfig["GLOBAL_REGION"]})
			@csv_content = CSVBridge.parse(content_of(csv_file), headers: true)
			validate_csv_headers
			@csv_content.each_with_index do |record, index|
				record_hash = validate_and_format_csv_record(record)
				if record_hash[:status] == :success
					software = Directory::Software.find_by(name: record_hash[:record][:name])
					software_object = ActionController::Parameters.new(record_hash[:record]).permit(ALLOWED_HEADERS)
					if software
						software.attributes = software_object
					else
						software = Directory::Software.new(software_object)
					end
					failed_records << failed_record_hash(index + 2, record["name"], software.errors.full_messages.join(',')) unless software.save
				else
					failed_records << failed_record_hash(index + 2, record["name"], record_hash[:errors])
				end
			end
			if failed_records.empty?
				puts "Successfully Populated SaaS Directory"
			else
				puts "Partially Populated SaaS Directory. Following records failed:"
				failed_records.each { |record| puts "Row: #{record[:index]}: #{record[:name]} -> #{record[:error]}" }
			end
		rescue => e
			puts "Error while populating Saas Directory: #{e}"
		end
	end

	private

		def validate_csv_headers
			extra_headers = @csv_content.headers - ALLOWED_HEADERS
			raise "Invalid fields for software (#{extra_headers.join(',')})" unless extra_headers.empty?
		end

		def validate_and_format_csv_record(record)
			errors = []
			record_hash = record.each_with_object({}) do |(field, value), hash|
				unless field.to_sym == :image_data
					value = value&.strip
					max_length = ((TYPE_MAPPING[field] == :text) ? MAX_TEXT_LENGTH : MAX_STRING_LENGTH)
					errors << "#{field}: Field too long - max #{max_length} chars allowed" and next if value.length > max_length
				end
				case TYPE_MAPPING[field]
				when :array
					hash[field.to_sym] = value&.split(',')&.map(&:strip)
				when :boolean
					begin
						hash[field.to_sym] = value&.to_bool
					rescue
						errors << "#{field}: Not a valid Boolean value - #{value}"
					end
				else
					hash[field.to_sym] = value
				end
			end
			if errors.empty?
				{ status: :success, record: record_hash }
			else
				{ status: :failure, errors: errors.join(',') }
			end
		end

		def failed_record_hash(index, name, error)
			{ index: index, name: name, error: error }
		end

		def content_of(csv_file)
			csv_file.force_encoding('utf-8').encode('utf-16', undef: :replace, invalid: :replace, replace: '').encode('utf-8')
		end
end

# To invoke this script from supreme
# require_relative 'utility_scripts/populate_saas_directory.rb'
# bucket_name = 'fstools-staging'
# PopulateSaasDirectory.new.add_software('test.csv', bucket_name)
