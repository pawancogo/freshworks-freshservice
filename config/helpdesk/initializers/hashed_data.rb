module HashedData
	YAML.load_file(File.join(Rails.root,'config','hashed_data.yml'))[Rails.env].each { |k, v|
		const_set(k.upcase, v)
	}
end