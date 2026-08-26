const CLIENT_VIEW_DEFAULT = 'allclients';
const CLIENT_VIEW_ACTIVE = 'active';
const CLIENT_VIEW_IN_ACTIVE = 'inactive';

// To be removed once clients-filter API is ready
const CLIENT_LIST_VIEWS = {
  allclients: {
    id: CLIENT_VIEW_DEFAULT,
    name: 'fs.common.module_views.default_views.' + CLIENT_VIEW_DEFAULT,
    default: true,
    params: {},
    query_hash: [],
    order_by: 'health',
    order_type: 'desc',
  },
  active: {
    id: CLIENT_VIEW_ACTIVE,
    name: 'fs.common.module_views.default_views.' + CLIENT_VIEW_ACTIVE,
    default: true,
    params: {},
    query_hash: [],
    order_by: 'health',
    order_type: 'desc',
  },
};

export {
  CLIENT_LIST_VIEWS,
  CLIENT_VIEW_DEFAULT,
  CLIENT_VIEW_ACTIVE,
  CLIENT_VIEW_IN_ACTIVE,
};
