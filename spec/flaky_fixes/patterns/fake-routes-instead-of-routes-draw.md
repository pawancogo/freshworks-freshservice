# `fake_routes` Instead of `routes.draw`
**Contributor**: velbharathi (3787b29, PR #36425)

**Symptom**: Routes defined via `routes.draw` in one spec leak into subsequent specs, causing routing conflicts or unexpected matches.

**Before:**
```ruby
before do
  routes.draw do
    get 'test_render_errors' => 'support/v2/rts#test_render_errors'
  end
end

after do
  Helpkit::Application.reload_routes!
end
```

**After:**
```ruby
require_relative '../../support/routes_helper'
include RoutesHelper

before do
  fake_routes do
    get 'test_render_errors' => 'support/v2/rts#test_render_errors'
  end
end
```

**Helper implementation** (`spec/support/routes_helper.rb`):
```ruby
module RoutesHelper
  def fake_routes(&block)
    @routes = @routes.dup
    @routes.formatter.clear
    ActionDispatch::Routing::Mapper.new(@routes).instance_exec(&block)
  end
end
```

**Why**: `routes.draw` modifies the global routing table. Even with `reload_routes!` in `after`, there's a window where other specs see the modified routes. `fake_routes` duplicates the route set so changes are local to the test.

**RuboCop enforcement**: `PreventGlobalRouteDrawing` cop flags `routes.draw` usage in spec files.

---
