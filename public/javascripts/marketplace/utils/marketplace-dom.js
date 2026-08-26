!(function($) {
    $(document).on('click.itil_new_form', '.new_ticket_sidebar.widget:not(.load_remote, .load_on_click, .dialog-widget)  h3,.new_change_sidebar.widget:not(.load_remote, .load_on_click, .dialog-widget)  h3, .new_service_request_sidebar.widget:not(.load_remote, .load_on_click, .dialog-widget)  h3', function(ev) {
        $(this).parent().toggleClass('inactive');
    });

})(window.jQuery);