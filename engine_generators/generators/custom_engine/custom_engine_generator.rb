# frozen_string_literal: true

class CustomEngineGenerator < Rails::Generators::NamedBase
  source_root File.expand_path('../templates', __FILE__)

  class_option :namespace, type: :string, default: false, banner: "custom namespace like: itil"

  def create_custom_engine
    unless File.exist?("#{_component_path}#{file_name}")

      @namespace = options[:namespace]

      # controllers
      path_name = _with_namespace("#{file_name}/app/controllers")
      FileUtils.mkdir_p(path_name)

      template "application_controller.erb", "#{path_name}/application_controller.rb"

      # delegators
      path_name = _with_namespace("#{file_name}/app/delegators")
      FileUtils.mkdir_p(path_name)

      # validations
      path_name = _with_namespace("#{file_name}/app/validations")
      FileUtils.mkdir_p(path_name)

      # config folders
      Dir.mkdir("#{_component_path}#{file_name}/config")
      template "privileges.erb", "#{_component_path}#{file_name}/config/privileges.rb"
      template "routes.erb", "#{_component_path}#{file_name}/config/routes.rb"

      # lib
      path_name = "#{_component_path}#{file_name}/lib/#{file_name}"
      FileUtils.mkdir_p(path_name)
      template "module.erb", "#{path_name}.rb"
      template "engine.erb", "#{path_name}/engine.rb"

      # spec
      path_name = _with_namespace("#{file_name}/spec/controllers")
      FileUtils.mkdir_p(path_name)
      path_name = _with_namespace("#{file_name}/spec/helpers")
      FileUtils.mkdir_p(path_name)
      template "spec_helper.erb", "#{_component_path}#{file_name}/spec/spec_helper.rb"

      # gemspec
      template "gemspec.erb", "#{_component_path}#{file_name}/#{file_name}.gemspec"

      # bin/rails
      template "rails.erb", "#{_component_path}#{file_name}/bin/rails"

      inject_into_file 'Gemfile', before: "end\n# custom_engines ends here" do
        "  gem '#{file_name}'\n"
      end

      inject_into_file 'config/routes/components.rb', before: "\n  # custom_engines ends here" do
        "  mount #{class_name}::Engine => '/', as: :#{file_name}_engine\n"
      end
    end

  end

  private

  def _with_namespace(path)
    "#{_component_path}#{path}/#{_namespaced_file_name}"
  end

  def _namespaced_class_name
    @namespace ? "#{@namespace.camelize}::#{class_name}" : class_name
  end

  def _namespaced_route_url
    @namespace ? "#{@namespace}#{route_url}" : route_url
  end

  def _namespaced_file_name
    @namespace ? "#{@namespace}/#{file_name}" : file_name
  end

  def _component_path
    'components/'
  end

  # this method is not present in rails 7
  def controller_class_path
    name.include?('/') ? name.split('/') : name.split('::')
  end
end
