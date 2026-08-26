jQuery("document").ready(function ($) {
  var $moduleCustForm = $("#module_customization_form");
  var $moduleCustFormSubmit = $("#module_customize_submit");

  // Enter action in form triggers form submit
  $moduleCustForm.on("keyup", function (e) {
    if ((e.which || e.keyCode) === ItilUtil.KEYS.ENTER && !e.shiftKey) {
      e.preventDefault();
      $moduleCustFormSubmit.click();
    }
  });

  // Page form submit
  $moduleCustFormSubmit.click(function () {
    var $submitBtn = $(this);
    $submitBtn.addClass("disabled");

    var serializedDate = $moduleCustForm.serializeObject();
    var token = serializedDate.authenticity_token;
    var lang = serializedDate.language;

    delete serializedDate.authenticity_token;
    delete serializedDate.language;

    var payload = {
      lang: lang,
      module_names: serializedDate,
      authenticity_token: token,
    };

    privateApiAjax({
      url: API_V2_PATH + "/custom_translation/primary_language",
      type: "post",
      dataType: "json",
      contentType: "application/json",
      data: ItilUtil.protoJSONStringify(payload),
      success: function (data, status) {
        toastr.success(
          I18n.t("js_translations.custom_translation.form_success")
        );
        window.location.reload();
      },
      error: function (err) {
        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
        $submitBtn.attr("disabled", false);
      },
    });
  });
});
