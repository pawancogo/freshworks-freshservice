# frozen_string_literal: true
EmberCli.configure do |c|
  c.app :frontend
end

if Rails.env.development? && defined?(WEBrick::HTTPRequest)
	WEBrick::HTTPRequest.send(:remove_const, "MAX_URI_LENGTH") if WEBrick::HTTPRequest.const_defined?("MAX_URI_LENGTH")
  WEBrick::HTTPRequest.const_set("MAX_URI_LENGTH", 10240)
end

$ember_asset_URL = "#{$ember_asset_host_url_https.sample}/a"
if Rails.env.production? || Rails.env.staging? || ENV['DEV_CONTAINER'] # skip ember dependency for rails
	$commit_hash = `git log --pretty=format:%H --max-count=1 -- ./frontend/`
	module EmberCli
		def skip?
    	true
  	end
  	
  	class PathSet
  		def tmp
	      @tmp ||= Rails.root.join("tmp","ember").tap(&:mkpath)
	    end
  	end
  	
		class App
			def root_path
				$ember_asset_URL
			end

			def dist_path 
				$ember_asset_URL
			end
		end

		module Deploy
			class File 
				def index_file
					return "#{$ember_asset_URL}/index.html" if ENV['DEV_CONTAINER']

					"#{$ember_asset_URL}/index-#{$commit_hash}.html"
				end

		 		def index_html
					URI.open(index_file).read
		    end
			end 
		end
	end
end

