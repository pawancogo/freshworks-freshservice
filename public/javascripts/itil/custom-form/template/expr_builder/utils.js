var EXP_BUILDER_UTILS = (function($) {
    var methods = {};
    // Used for generating selector pattern
    methods.indentPattern = function(indent) {
        var a = '';
        for (var i = 0; i <= indent; i++) {
            a = a + i + '_';
        }
        return a;
    };

    methods.placeholderHandler = function(target, mode) { // mode - override default toggle behaviour
        var placeholder_div = $('.workflow-placeholder-info'),
            $target = $(target),
            modal = $('.expression-builder-modal');
        if (mode ? mode === "close" : placeholder_div.hasClass('open')) {
            placeholder_div.removeClass('open');
            placeholder_div.data("click-src", "");
            text = EXP_BUILDER_UTILS.getPlaceholderText(target, "add");
            modal.css({
                left: '50%'
            });
        } else if (mode ? mode === "open" : !placeholder_div.hasClass('open')) {
            placeholder_div.addClass('open');
            placeholder_div.data("click-src", $target);
            placeholder_div.css({
                left: modal.width()
            });

            if (!$('.workflow-custom-app').is(':visible') || $('#placeholdersTabs li.active').length == 0)
                $('#placeholdersTabs a:first').tab('show');

            text = EXP_BUILDER_UTILS.getPlaceholderText(target, "remove")
            modal.css({
                left: '30%'
            });
        }
        $('.workflow-custom-app .l_placeholder').removeClass('active');
        if ($(target).data("src") !== "placeholder-no-change-text") {
            $target.text(text);
        }
    };

    methods.getPlaceholderText = function(target, mode) {
        var placeholderText = (mode === "add") ? I18n.t('js_translations.insert_placeholder') : I18n.t('js_translations.hide_placeholder');
        return (EXP_BUILDER_UTILS.isCustomApp(target) || $(target).data("target")) ? "{+}" : placeholderText;
    }

    methods.isCustomApp = function(el) { return ($(el).data("src") === "custom-app-payload"); };

    methods.closePopupIfOpen = function (containerSelector, closeButtonSelector) {
        var container = jQuery(containerSelector);
        if (container.hasClass('open')) {
            var closeButton = closeButtonSelector ? container.find(closeButtonSelector) : container.find('.x_close'); 
            if (closeButton.length) {
                closeButton.click();
            }
        }
    }
    return methods;
})(jQuery);
