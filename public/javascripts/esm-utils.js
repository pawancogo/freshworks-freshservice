var ESM_UTILS = (function($) {
  var methods = {};

  methods.toggleList = function(row_selector, next_toggle){
    jQuery(document).ready(function(){
      jQuery(row_selector).on("click", function () {
        jQuery(this).nextUntil(next_toggle).toggle();
        jQuery(this).toggleClass('collapsed');
      });
    });
  }

  methods.accordion = function(sourceElm, targetElm){
    $(sourceElm).toggleClass('collapsed');
    $(targetElm).toggle();
  }

  methods.disableFormElements = function(form_name, submit_class, add_actions){
    jQuery(document).ready(function($){
      jQuery(form_name).find('input, textarea, a, select').addClass('disabled');
      jQuery(submit_class).addClass('disabled');
      jQuery(add_actions).addClass('disabled');
    });
  }

  methods.url_generator = function(workspace_id, existing_url, api_v2_path){
    var modified_url = "/ws/"+workspace_id+existing_url;
    return api_v2_path ? API_V2_PATH+modified_url : modified_url;
  }

  methods.workspacePathArray = function(paths, data) {
    if(data.workspace_data){
      var route_ws_id = data.workspace_data.current;
      return ['ws', route_ws_id].concat(paths);
    }
    else
      return paths;
  }

 return methods;
})(jQuery);