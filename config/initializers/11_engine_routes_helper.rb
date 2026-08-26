# frozen_string_literal: true

module Itildesk

  module Mapper

    def public_routes_for(_api_routes, options={})
      _itildesk_api_ do
        local_scope = options.delete(:scope) || ''
        
        scope '/v2' do
          scope local_scope, options, &_api_routes
        end
      end
    end

    def private_routes_for(_api_routes, options={})
      _itildesk_api_ do
        local_scope = options.delete(:scope) || ''

        scope '/_', defaults: { version: 'private' } do
          scope local_scope, options, &_api_routes
        end
      end
    end

    # private routes without underscore
    def internal_private_routes_for(_api_routes, options={})
      _itildesk_api_ do
        namespace = options.delete(:namespace) || ''
        version = options.delete(:version) || 'private'

        scope '', defaults: { version: version } do
          scope namespace, options, &_api_routes
        end
      end
    end

    def esm_routes_for(routes, options={})
      constraints Workspace::Path::WebPath.new do
        scope :ws, as: :workspaces do
          scope '/:workspace_id', constraints: { workspace_id: /\d+/ }, &routes
        end
      end
    end

    private

    def _itildesk_api_
      scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
        yield
      end
    end
  end

end

ActionDispatch::Routing::Mapper.prepend(Itildesk::Mapper)