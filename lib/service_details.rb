module ServiceDetails
	config = YAML.load_file("#{Rails.root}/config/micro_service.yml")[Rails.env]
	MICRO_SERVICE = config.symbolize_keys!
end