module Cmdb::ProbeDetails

	YAML.load_file("#{Rails.root}/config/probe.yml")[Rails.env].each do |k, v|
	  const_set(k.upcase, v)
	end

end
