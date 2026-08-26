MISPLACED_ASSETS = lambda do |logical_path, filename|
	filename.include?('/fonts/') || filename.include?('/images/') || filename.include?('/cdn-ignored/')
end

Rails.application.config.assets.precompile = ["cdn/*", MISPLACED_ASSETS]