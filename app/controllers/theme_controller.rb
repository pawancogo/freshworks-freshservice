class ThemeController < ApplicationController
	skip_before_action :set_cache_buster, :check_privilege, :verify_authenticity_token

	before_action :set_http_cache_headers

	THEME_COMPASS_SETTINGS = {
		syntax: :scss, 
		always_update: true, 
		style: :compressed,
		sprockets: {
			context: ActionController::Base.helpers,
			environment: Rails.application.assets
		}
	}.freeze

	def index
		respond_to do |format|
		  format.css  { render body: compile_scss, content_type: "text/css" }
		end
	end

	private

		def scoper_cache_key
			if scoper
				[self.class::THEME_VERSION, scoper.id, scoper.updated_at.to_i].join("/")
			else
				self.class::THEME_VERSION
			end
		end

		def set_http_cache_headers
			expires_in 2.months.to_i, public: true
		end

    def compile_scss(scss = scss_template)
      # environment = ::Rails.application.assets
      # environment = environment.instance_variable_get("@environment") if environment.is_a?(Sprockets::Index)
      # context = environment.context_class.new({})
      # THEME_COMPASS_SETTINGS[:custom] = {:resolver => ::Sass::Rails::Resolver.new(context)}

			_opts = Compass.configuration.to_sass_engine_options.merge(THEME_COMPASS_SETTINGS)

			# adding this as a backup here becaue Rails.application.assets is nil when classes are eager_loaded
			_opts[:sprockets][:environment] ||= Rails.application.assets
			# Appending the theme load path as partial scss includes 
			# will be from the root src dir when reading from a file
			_opts[:load_paths] << theme_load_path
			_opts[:load_paths] << "#{Rails.root}/public/images"
      _opts[:load_paths] << "#{Rails.root}/public/assets"

			Sass::Engine.new(scss, _opts).render
		end
		
	protected

		def cache_key
			"#{scoper_cache_key}#{request.fullpath}"
		end

		def theme_load_path
			@theme_load_path ||= "#{Rails.root}/public/src"	
		end

		def render_from_cache?
			true
		end

		def scss_template

			_output = []

			# Getting settings from model pref
			_output << theme_settings(scoper.preferences) if(scoper.respond_to?(:preferences))

			# Appending Data from base css file 
			_output << read_scss_file(self.class::THEME_URL) if(File.exist?(self.class::THEME_URL))

			# Appending custom css if it is a portal theme
			_output << custom_css

			_output.join("")
		end	

		def theme_settings(settings)
			@theme_settings ||= self.class::THEME_ALLOWED_OPTS.map { |k|
				settings[k].present? ? "$#{k}:#{settings[k]};" : ""
			}
		end

		def read_scss_file(file_url)
			@theme_template ||= render_to_string(:file => file_url)
		end
		
		def custom_css
			scoper.custom_css if(feature?(:css_customization) && scoper.respond_to?(:custom_css))
		end
		
end
