#temp patch for StringIO deprecation of original filename method in rails3
class Import::Servicenow::StringIoPatch < StringIO
	attr_accessor :original_filename
	attr_accessor :content_type
end