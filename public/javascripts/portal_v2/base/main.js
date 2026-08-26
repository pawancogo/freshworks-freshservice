var LAYOUT_TEMPLATES, PAGES_TEMPLATES, PARTIALS;
var DOC_BODY, PAGE_MAIN;

function isSkinnedPage() {
  return V2_SKINNED_PAGE_TOKENS.indexOf(PORTAL.current_page_name) !== -1;
}

jQuery(document).ready(function() {
  replaceCustomTemplates();
  
  DOC_BODY = document.getElementsByTagName('body')[0];
  PAGE_MAIN = document.getElementById('page-main');

  portalHeader();
  jQuery('footer').html(LAYOUT_TEMPLATES.footer()); 
  if (PORTAL.explore_agent_portal && HAS_ADMIN_PRIVILEGE && !FEATURES.msp){
    jQuery('customise-cta').html(PARTIALS.customise_button()); 
  }

  if (portal.page_type && portal.page_type === 'freshdesk'){
    jQuery('#header-main, #footer-main').remove();
  }
  DOC_BODY.setAttribute('page', PORTAL.current_page_name);

  jQuery.ajaxSettings.headers = {}
  jQuery.ajaxSettings.headers["X-CSRF-Token"] = jQuery('meta[name="csrf-token"]').attr('content');
  
  //Giving option to disable delegation across portal pages
  jQuery('#remove-delegation-header').on(portalUtils.EVENTS.CLICK, function(){
    performServerCall({
      url: API_URLS.profile.destroyDelegation,
      type: 'DELETE',
    }).then(function(response){
      if( response.delegate === null){
        new FSToastr({
          message: I18n.t('portal.profile.delegate_off_msg'),
          type: "success"
        }, true);
        jQuery('.delegate-approvals-sec').addClass('hide');
        jQuery('.delegation-approval-banner').addClass('hide-imp');
        jQuery('#before-delegation').removeClass('hide');
      } 
    });
  });  

  // Initialize Tabs 
  var portalTabs = new PortalTabs();
  portalTabs.init();

  var $omnibarTriggerButton;
  jQuery('body').on('click', '#omnibar-container', function(e){
    $omnibarTriggerButton = jQuery('#omnibar-trigger-button');
    if(!$omnibarTriggerButton.is(e.target) && $omnibarTriggerButton.has(e.target).length == 0) {
      var openOmnibarEvent = new CustomEvent('showOmnibar');
      var omnibarButton = document.querySelector('[data-omnibar-event-target]');
      omnibarButton.dispatchEvent(openOmnibarEvent);
      e.preventDefault();
    }
  });

  if(!isSkinnedPage() && window.FEATURES.freddy_agent_enabled) {
    addFreddyAiAgent();
  }
  if(getParams().fonts) return DesignerFontsRouter();

  if(!isSkinnedPage())
    Router();
});

/* 
  Customisation logic for new HBS Customisation
    - Will replace the actual template with the customised template in the template objects
    - Will be rendering the page layout only if it is available in the custom pages - for better FCP
*/
function replaceCustomTemplates() {
  var custom_page_templates = CUSTOM_PAGES.pages;
  var custom_layout = CUSTOM_PAGES.layout;

  for(var template in custom_page_templates) {
    PAGES_TEMPLATES[template] = HBSUtils._renderParamterizedTemplate.bind(null, Handlebars.compile(custom_page_templates[template]), GLOBAL_CONTEXT_FOR_TEMPLATES);
  }

  for(var template in custom_layout) {
    LAYOUT_TEMPLATES[template] = HBSUtils._renderParamterizedTemplate.bind(null, Handlebars.compile(custom_layout[template]), GLOBAL_CONTEXT_FOR_TEMPLATES);
  }

  if(CUSTOM_PAGES.layout && CUSTOM_PAGES.layout.page_layout)
    jQuery('#layout-container').html(LAYOUT_TEMPLATES.page_layout());
}
