# frozen_string_literal: true
require 'active_support/inflector'
module RuboCop
  module Cop
    module Zeitwerk
      class Naming < RuboCop::Cop::Base
        MSG = 'Class/module name does not match Zeitwerk convention. Expected : %<expected>s'

        # Took this from ActiveSupport::Dependencies.autoload_paths
        # paths = ["app/blueprints/",
        #          "app/consumers/",
        #          "app/controllers/",
        #          "app/controllers/concerns/",
        #          "app/drops/",
        #          "app/extractors/",
        #          "app/helpers/",
        #          "app/mailers/",
        #          "app/models/",
        #          "app/models/concerns/",
        #          "app/proxies/",
        #          "app/services/",
        #          "app/workers/",
        #          "api/app/controllers/",
        #          "lib/",
        #          "api/app/blueprints/",
        #          "api/app/constants/",
        #          "api/app/decorators/",
        #          "api/app/delegators/",
        #          "api/app/services/",
        #          "api/app/validations/",
        #          "api/app/validators/",
        #          "api/app/views/",
        #          "api/app/workers/",
        #          "api/lib/",
        #          "api/app/controllers/concerns/",
        #          "vendor/gems/will_filter/app/controllers/",
        #          "vendor/gems/will_filter/app/helpers/",
        #          "vendor/gems/will_filter/app/models/",
        #          "vendor/gems/highcharts-rails/app/assests/",
        #          "vendor/gems/has_flexiblefields/app/assests/",
        #          "vendor/gems/has_flexiblefields/app/controllers/",
        #          "vendor/gems/has_flexiblefields/app/models/",
        #          "vendor/gems/has_flexiblefields/lib/",
        #          "vendor/gems/acts_as_voteable/lib/",
        #          "test/mailers/previews/"]
        # escaped_paths = paths.map { |p| Regexp.escape(p) }
        # all_paths = escaped_paths.flat_map do |p|
        #   [Regexp.new(p), %r{components/[^/]+/#{p}}]
        # end
        # all_paths.sort_by! { |r| -r.source.length }
        # ROOTS_REGEX = /\A(#{Regexp.union(all_paths)})/

        ROOTS_REGEX = %r{\A((?-mix:(?-mix:components/[^/]+/vendor/gems/has_flexiblefields/app/controllers/)|(?-mix:components/[^/]+/vendor/gems/has_flexiblefields/app/assests/)|(?-mix:components/[^/]+/vendor/gems/highcharts\-rails/app/assests/)|(?-mix:components/[^/]+/vendor/gems/has_flexiblefields/app/models/)|(?-mix:components/[^/]+/vendor/gems/will_filter/app/controllers/)|(?-mix:components/[^/]+/vendor/gems/will_filter/app/helpers/)|(?-mix:components/[^/]+/vendor/gems/will_filter/app/models/)|(?-mix:components/[^/]+/vendor/gems/has_flexiblefields/lib/)|(?-mix:components/[^/]+/vendor/gems/acts_as_voteable/lib/)|(?-mix:vendor/gems/has_flexiblefields/app/controllers/)|(?-mix:components/[^/]+/api/app/controllers/concerns/)|(?-mix:vendor/gems/has_flexiblefields/app/assests/)|(?-mix:vendor/gems/highcharts\-rails/app/assests/)|(?-mix:components/[^/]+/app/controllers/concerns/)|(?-mix:vendor/gems/has_flexiblefields/app/models/)|(?-mix:vendor/gems/will_filter/app/controllers/)|(?-mix:components/[^/]+/test/mailers/previews/)|(?-mix:components/[^/]+/api/app/validations/)|(?-mix:components/[^/]+/api/app/controllers/)|(?-mix:components/[^/]+/app/models/concerns/)|(?-mix:components/[^/]+/spec/helpers/)|(?-mix:spec/support/)|(?-mix:components/[^/]+/api/app/delegators/)|(?-mix:components/[^/]+/api/app/decorators/)|(?-mix:components/[^/]+/api/app/blueprints/)|(?-mix:vendor/gems/will_filter/app/helpers/)|(?-mix:components/[^/]+/api/app/validators/)|(?-mix:vendor/gems/has_flexiblefields/lib/)|(?-mix:components/[^/]+/api/app/constants/)|(?-mix:vendor/gems/will_filter/app/models/)|(?-mix:components/[^/]+/api/app/services/)|(?-mix:components/[^/]+/api/app/workers/)|(?-mix:vendor/gems/acts_as_voteable/lib/)|(?-mix:components/[^/]+/app/controllers/)|(?-mix:components/[^/]+/app/extractors/)|(?-mix:components/[^/]+/app/blueprints/)|(?-mix:components/[^/]+/app/consumers/)|(?-mix:components/[^/]+/api/app/views/)|(?-mix:components/[^/]+/app/services/)|(?-mix:api/app/controllers/concerns/)|(?-mix:components/[^/]+/app/workers/)|(?-mix:components/[^/]+/app/proxies/)|(?-mix:components/[^/]+/app/mailers/)|(?-mix:components/[^/]+/app/helpers/)|(?-mix:components/[^/]+/app/models/)|(?-mix:components/[^/]+/app/validations/)|(?-mix:components/[^/]+/app/delegators/)|(?-mix:components/[^/]+/app/constants/)|(?-mix:components/[^/]+/app/drops/)|(?-mix:app/controllers/concerns/)|(?-mix:components/[^/]+/api/lib/)|(?-mix:test/mailers/previews/)|(?-mix:components/[^/]+/lib/)|(?-mix:api/app/controllers/)|(?-mix:api/app/validations/)|(?-mix:app/models/concerns/)|(?-mix:app/models/features/)|(?-mix:api/app/validators/)|(?-mix:api/app/delegators/)|(?-mix:api/app/decorators/)|(?-mix:api/app/blueprints/)|(?-mix:api/app/constants/)|(?-mix:api/app/services/)|(?-mix:api/app/workers/)|(?-mix:app/controllers/)|(?-mix:app/blueprints/)|(?-mix:app/extractors/)|(?-mix:api/app/views/)|(?-mix:app/consumers/)|(?-mix:app/services/)|(?-mix:app/helpers/)|(?-mix:app/mailers/)|(?-mix:app/proxies/)|(?-mix:app/workers/)|(?-mix:app/models/)|(?-mix:app/drops/)|(?-mix:api/lib/)|(?-mix:lib/)))}

        def on_class(node)
          check_node(node)
        end

        def on_module(node)
          check_node(node)
        end

        private

        def relative_to_root(file_path)
          file_path.gsub(ROOTS_REGEX, '')
        end

        def check_node(node)
          return unless valid_rb_file?
          return unless innermost_node?(node)
          expected = expected_class_or_mod_name
          actual_parts = node.each_ancestor(:module, :class).map { |n| n.identifier.const_name }.reverse
          actual_parts << node.identifier.const_name
          return if expected.nil? or expected == actual_parts.join('::')
          add_offense(
            node.identifier,
            message: format(MSG, expected: expected)
          )
        end
        def innermost_node?(node)
          return false if node.module_type? && node.identifier.const_name == 'ClassMethods'
          return true if node.each_descendant(:class, :module).all? { |child| child.identifier.const_name == 'ClassMethods' }
          !node.each_child_node(:module, :class).any?
        end
        def expected_class_or_mod_name
          parts = get_relative_path&.split('/')
          parts&.map { |p| camelize_with_acronyms(p) }.join('::')
        end
        def get_relative_path
          relative_path = relative_to_root(relative_file_path)
          relative_path.sub!(/\.rb$/, '')
        end
        def relative_file_path
          Pathname.new(processed_source.file_path).relative_path_from(Pathname.pwd).to_s
        end
        def  valid_rb_file?
          !processed_source.file_path.include?('node_modules') && processed_source.file_path.end_with?('.rb') && !processed_source.file_path.end_with?('_spec.rb')
        end
        def camelize_with_acronyms(str)
          str.split('_').map { |part| ActiveSupport::Inflector.camelize(part) }.join
        end
      end
    end
  end
end
