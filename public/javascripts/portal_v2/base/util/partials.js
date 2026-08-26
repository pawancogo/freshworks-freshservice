var GLOBAL_CONTEXT_FOR_TEMPLATES = {
  portal     : PORTAL,
  user_info  : USER_INFO,
  page_urls  : PAGE_URLS,
  api_urls   : API_URLS,
  temp_flags : TEMP_FLAGS,
  features   : FEATURES
};

var LAYOUT_TEMPLATES    = HBSUtils.getTemplates('support_v2/layout', GLOBAL_CONTEXT_FOR_TEMPLATES);
var PAGES_TEMPLATES     = HBSUtils.getTemplates('support_v2/pages', GLOBAL_CONTEXT_FOR_TEMPLATES);
var PARTIALS            = HBSUtils.getTemplates('support_v2/partials', GLOBAL_CONTEXT_FOR_TEMPLATES);
var COMPONENT_TEMPLATES = HBSUtils.getTemplates('support_v2/components');
var GUEST_PARTIALS      = HBSUtils.getTemplates('support_v2/guest', GLOBAL_CONTEXT_FOR_TEMPLATES);

if (isPortalDesignerEnabled) {
  var version = 2.1; // TODO: should not be hardcoded
  jQuery.extend(LAYOUT_TEMPLATES, HBSUtils.getTemplates('support_v2/v' + version + '/layout', GLOBAL_CONTEXT_FOR_TEMPLATES));
  jQuery.extend(PAGES_TEMPLATES, HBSUtils.getTemplates('support_v2/v' + version + '/pages', GLOBAL_CONTEXT_FOR_TEMPLATES));
}

for (var _partial in PARTIALS) {
  Handlebars.registerPartial(_partial, PARTIALS[_partial]);
}