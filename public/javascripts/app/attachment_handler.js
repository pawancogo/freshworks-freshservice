jQuery(document).ready(function(){

  jQuery(document).on("click", ".has_attachment_form", function(){ 
    var form = jQuery(this).closest("form").length > 0 ? jQuery(this).closest("form") : jQuery("form:last");
    if(form.valid()) {
      form.find("input[type='file'][id*='_file']").prop("disabled", true);
    }
  });

});
