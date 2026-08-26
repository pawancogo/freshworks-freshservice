require 'new_feature'
class NewFeature
	FEATURES = {}
	YAML.load_file(File.join(Rails.root, 'config', 'temp_features.yml'))["new_features"].each do |feature|
		FEATURES[feature] = NewFeature.new(feature)
		MemoizeUntil.add_to(:week, feature)
	end

	def self.get_id(key)
		get(key).to_i
	end

	def self.get(key)
		FEATURES[key].get
	end

	def self.set_id(key, val)
		FEATURES[key].store!(val)
	end

	def self.enabled?(key)
		!get(key).nil?
	end

	def self.greater_than?(key, id)
		config_id = get_id(key)
		config_id == 0 ? false : id > config_id
	end

	# API for test cases.
	def self.clear(key)
		FEATURES[key].clear
	end
end