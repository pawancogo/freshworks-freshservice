require 'rubygems'

# This is a workaround for Ruby 3.0+ where File.exists? is deprecated (https://bugs.ruby-lang.org/issues/17391)
# The only place where this patch is required is compass-1.0.3 gem. This patch can be removed once compass gem is deprecated
# in favour of a maintained alternative.
module FilePatch
  def self.included(base)
    base.singleton_class.class_eval do
      def exists?(...)
        exist?(...)
      end
    end
  end
end

ENV['RAILS_ENV'] ||= "development"

if ENV['RAILS_ENV'] == "development"
	ENV["GRPC_VERBOSITY"] = "NONE"
	ENV["GRPC_TRACE"] = ""
end

File.include(FilePatch)

# Set up gems listed in the Gemfile.
ENV['BUNDLE_GEMFILE'] ||= File.expand_path('../../Gemfile', __FILE__)

# Enable bootsnap for all environments
if ENV['RAILS_ENV'] == 'staging' && ENV['IGNORE_BOOTSNAP_CACHE'] == 'false'
  require 'bootsnap/setup'
  Bootsnap.setup(
    cache_dir: '/data/freshservice/shared/bootsnap-cache',
    ignore_directories: ['node_modules'],
    development_mode: false,
    load_path_cache: true,
    compile_cache_iseq: true,
    compile_cache_yaml: true,
    readonly: true  # Read-only: cache is precompiled during Docker build, no runtime updates needed
  )
elsif ENV['RAILS_ENV'] == "development"
  puts "Running with bootsnap"
  require 'bootsnap/setup'
  Bootsnap.log!
  Bootsnap.setup(
    cache_dir: 'tmp/cache',          # Path to your cache
    ignore_directories: ['node_modules'],     # Directory names to skip.
    development_mode: true,
    load_path_cache: true,                 # Optimize the LOAD_PATH with a cache
    compile_cache_iseq: true,                 # Compile Ruby code into ISeq cache, breaks coverage reporting.
    compile_cache_yaml: true,                 # Compile YAML into a cache
    readonly: false,                 # Allow cache updates as code changes in development
  )
end